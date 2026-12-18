require "test_helper"

# Tarefa › Subtarefas › Passos: passos direto no card, progresso e passo que vira subtarefa.
class StepTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @card = @project.cards.create!(title: "Lançar app", area: @project.areas.first)
    as users(:one)
  end

  test "passo fica num card ou numa solução, só num dos dois" do
    sol = @card.solutions.create!(title: "Loja")
    assert_not Step.new(title: "Solto").valid?
    assert_not Step.new(title: "Duplo", card: @card, solution: sol).valid?
    assert Step.new(title: "No card", card: @card).valid?
    assert Step.new(title: "Na solução", solution: sol).valid?
    assert_raises(ActiveRecord::StatementInvalid) { Step.insert_all!([ { title: "Banco", card_id: @card.id, solution_id: sol.id, created_at: Time.current, updated_at: Time.current } ]) }
  end

  test "prazo do passo não vem antes do início" do
    assert_not @card.steps.new(title: "X", starts_on: "2027-01-10", due_on: "2027-01-01").valid?
  end

  test "progresso conta passos do card, subtarefas e soluções em uso" do
    @card.add_step!(title: "Briefing").toggle_logged!
    @card.add_step!(title: "Revisão")
    child = @project.cards.create!(title: "Tela de login", parent: @card)
    @project.cards.create!(title: "Cancelada", parent: @card).cancel!("não")
    sol = @card.solutions.create!(title: "Loja", in_use: true)
    sol.steps.create!(title: "Publicar", done: true)
    assert_equal [ 2, 4 ], @card.reload.progress
    child.update_columns(stage: Card.stages[:finished])
    assert_equal [ 3, 4 ], @card.reload.progress
  end

  test "criar, editar, marcar e remover entram no histórico com valores neutros" do
    step = @card.add_step!(title: "Briefing", assignee_ids: [ users(:two).id, 999_999 ])
    assert_equal [ users(:two) ], step.assignees
    step.update_logged!(title: "Briefing final", due_on: "2027-02-01", position: 9)
    step.toggle_logged!
    step.remove_logged!
    logs = @card.activity_logs.order(:seq).where("what LIKE 'step.%'").map { [ it.what, it.from_value, it.to_value ] }
    assert_equal [
      [ "step.created", nil, "Briefing" ],
      [ "step.title", "Briefing", "Briefing final" ],
      [ "step.due_on", nil, "Briefing final · 2027-02-01" ],
      [ "step.done.on", nil, "Briefing final" ],
      [ "step.removed", nil, "Briefing final" ]
    ], logs
    assert @project.activity_intact?
  end

  test "reordena os passos do card" do
    a = @card.add_step!(title: "A")
    b = @card.add_step!(title: "B")
    @card.reorder_steps!([ b.id, a.id ])
    assert_equal %w[B A], @card.reload.steps.map(&:title)
  end

  test "passo vira subtarefa: leva título, responsável e datas e sai da lista" do
    step = @card.add_step!(title: "Testar no iPhone", starts_on: "2027-01-02", due_on: "2027-01-05", assignee_ids: [ users(:two).id ])
    child = step.to_subtask!
    assert_equal [ "Testar no iPhone", @card, users(:two), Date.new(2027, 1, 2), Date.new(2027, 1, 5) ], [ child.title, child.parent, child.owner, child.starts_on, child.due_date ]
    assert_empty @card.reload.steps
    assert_includes @card.activity_logs.pluck(:what), "step.to_subtask"
  end

  test "passo de solução também vira subtarefa do card e a solução se atualiza" do
    sol = @card.solutions.create!(title: "Loja", in_use: true)
    sol.steps.create!(title: "Feito", done: true)
    open = sol.steps.create!(title: "Aberto")
    child = open.to_subtask!
    assert_equal @card, child.parent
    assert sol.reload.done, "com o passo aberto fora, a solução fica concluída"
  end

  test "marcar passo de solução pelo passo segue a regra da solução" do
    sol = @card.solutions.create!(title: "Loja", in_use: true)
    step = sol.steps.create!(title: "Único")
    step.toggle_logged!(true)
    assert sol.reload.done
  end

  test "nas tarefas, a primeira subtarefa do formulário vira card filho" do
    @project.update!(flow: "tasks")
    card = @project.create_card!({ title: "Mudar de escritório" }, creator: users(:one), idea: { title: "Achar imóvel" })
    assert_equal [ "Achar imóvel" ], card.children.map(&:title)
    assert_empty card.solutions
  end
end
