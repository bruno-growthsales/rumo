require "test_helper"

# Passos e soluções em uso viram subtarefas (migração 20261218210000), sem mexer no histórico.
class StepConversionTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @card = @project.cards.create!(title: "Pedidos se perdem", impact: "Nenhum perdido", area: @project.areas.first)
    today = Date.current
    @ligar = Step.create!(card: @card, title: "Ligar pro fornecedor", position: 0, done: true, due_on: today + 2, assignee_ids: [ users(:two).id ])
    @escrever = Step.create!(card: @card, title: "Escrever roteiro", position: 1, starts_on: today, due_on: today + 5, assignee_ids: [ users(:one).id, users(:two).id ])
    @used = @card.add_solution!(title: "Canal único", impact: 9, confidence: 8, ease: 7, due_on: today + 9, assignee_ids: [ users(:two).id ])
    @used.update_columns(in_use: true)
    Step.create!(solution: @used, title: "Configurar formulário", position: 0, assignee_ids: [ users(:two).id ])
    Step.create!(solution: @used, title: "Avisar clientes", position: 1, done: true)
    @idea = @card.add_solution!(title: "Planilha", ready_criteria: "Todos usam")
    Step.create!(solution: @idea, title: "Montar planilha", done: true)
    Current.reset
  end

  test "passos viram subtarefas, solução em uso vira subtarefa com os passos dentro, histórico íntegro" do
    before = ActivityLog.where(project: @project).order(:seq).pluck(:id, :seq, :digest)

    StepConversion.run!

    assert_equal 0, Step.count
    kids = @card.reload.children
    assert_equal [ "Ligar pro fornecedor", "Escrever roteiro", "Canal único" ], kids.map(&:title)
    ligar, escrever, canal = kids
    assert_equal [ true, users(:two).id, Date.current + 2 ], [ ligar.finished?, ligar.owner_id, ligar.due_date ]
    assert_equal [ false, users(:one).id, Date.current, Date.current + 5 ], [ escrever.finished?, escrever.owner_id, escrever.starts_on, escrever.due_date ]
    assert_equal [ @used.id, users(:two).id, Date.current + 9 ], [ canal.solution_id, canal.owner_id, canal.due_date ]
    assert_equal [ [ "Configurar formulário", false, users(:two).id ], [ "Avisar clientes", true, nil ] ], canal.children.map { [ it.title, it.finished?, it.owner_id ] }

    # Ideia não usada: os passos seguem com ela, no critério de pronto.
    assert_equal "Todos usam\n[x] Montar planilha", @idea.reload.ready_criteria
    assert_equal [ @idea ], @card.ideas

    # Histórico: o que havia continua igual; cada card novo tem o registro neutro.
    assert_equal before, ActivityLog.where(id: before.map(&:first)).order(:seq).pluck(:id, :seq, :digest)
    assert @project.activity_intact?
    converted = ligar.activity_logs.find_by(what: "step.converted")
    assert_equal [ @ligar.id.to_s, "Ligar pro fornecedor", "Rumo" ], [ converted.from_value, converted.to_value, converted.actor_name ]
    assert_equal "Ana Souza, Caio Lima", escrever.activity_logs.find_by(what: "step.assignees").to_value
    assert_equal "solution.converted", canal.activity_logs.where(what: %w[solution.converted]).pick(:what)
    assert_equal %w[stage], ligar.activity_logs.where(what: "stage").pluck(:what), "feito: criado e marcado (vai para Finalizado)"
  end

  test "requisitos do planejamento passam a olhar a subtarefa da solução usada" do
    @card.move_to!(1)
    StepConversion.run!
    @card.reload
    keys = @card.missing.map { it[:key] }
    assert_not_includes keys, "choose_solution"
    assert_not_includes keys, "solutions_owner_due"
  end

  test "rodar de novo não faz nada" do
    StepConversion.run!
    assert_no_difference -> { Card.count } => 0, -> { ActivityLog.count } => 0 do
      StepConversion.run!
    end
  end
end
