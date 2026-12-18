require "test_helper"

# Modo tarefas e ICE desligado.
class TasksFlowTest < ActiveSupport::TestCase
  setup do
    @project = build_project
    as users(:one)
  end

  test "modelo Tarefas nasce sem travas e sem ICE" do
    project = Project.create_from_template!(name: "Agenda", template: "tasks", admin: users(:one))
    assert project.tasks?
    assert project.prioritized_by_none?
  end

  test "no modo tarefas o card anda livre até Finalizado" do
    @project.update!(flow: "tasks")
    card = @project.cards.create!(title: "Ligar para o contador")
    assert_empty card.requirements
    assert_equal 4, card.move_to!(4)
  end

  test "sem ICE a nota não é exigida na Ideia" do
    card = @project.cards.create!(title: "Atrasos", impact: "Nenhum", area: @project.areas.first)
    assert_includes card.missing.map { it[:key] }, "idea_scored"
    @project.update!(prioritization: "none")
    assert_empty card.reload.missing
  end

  test "prazo do card entra no histórico e vale como prazo" do
    @project.update!(flow: "tasks")
    card = @project.cards.create!(title: "Pagar boleto")
    card.update!(due_date: Date.new(2026, 12, 20))
    assert_equal Date.new(2026, 12, 20), card.due_on
    log = card.activity_logs.find_by(what: "field.due_date")
    assert_equal "2026-12-20", log.to_value
  end
end
