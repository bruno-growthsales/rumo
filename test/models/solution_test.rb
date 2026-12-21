require "test_helper"

class SolutionTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @card = @project.cards.create!(title: "Pedidos se perdem", impact: "Nenhum perdido", area: @project.areas.first)
    @solution = @card.add_solution!(title: "Canal único", impact: 9, confidence: 8, ease: 7, assignee_ids: [ users(:two).id ])
  end

  test "remover esconde a ideia sem perder os responsáveis" do
    @solution.discard!
    assert_empty @card.reload.solutions
    assert_equal [ @solution ], @card.discarded_solutions
    assert_equal "idea.removed", @card.activity_logs.reorder(:seq).last.what

    @solution.restore!
    sol = @card.reload.solutions.sole
    assert_equal [ users(:two) ], sol.assignees
    log = @card.activity_logs.reorder(:seq).last
    assert_equal [ "idea.restored", "Canal único", sol.id ], [ log.what, log.to_value, log.solution_id ]
    assert @project.activity_intact?
  end

  test "restaurar traz a ideia igual: notas de todos os métodos, campos, posição e responsáveis" do
    other = @card.add_solution!(title: "Planilha", impact: 3, confidence: 3, ease: 3)
    @solution.update!(reach: 1200, effort: 2.5, urgency: 7, risk_reduction: 4, moscow: "must", evidence: "3 reclamações",
                      starts_on: Date.current, due_on: Date.current + 7, ready_criteria: "Todos no canal", fallback_plan: "Voltar ao e-mail")
    keys = %w[title impact confidence ease reach effort urgency risk_reduction moscow evidence starts_on due_on ready_criteria fallback_plan position in_use card_id]
    before = @solution.reload.attributes.slice(*keys)

    @solution.discard!
    @solution.restore!

    sol = @card.reload.solutions.first
    assert_equal @solution, sol, "volta para a mesma posição, antes da ideia criada depois"
    assert_equal before, sol.attributes.slice(*keys)
    assert_equal [ users(:two) ], sol.assignees
    assert_equal [ @solution, other ], @card.solutions
    assert @project.activity_intact?
  end

  test "removida não conta na nota do card" do
    @card.add_solution!(title: "Planilha", impact: 3, confidence: 3, ease: 3)
    best = @card.reload.score
    assert_equal @solution.score, best
    @solution.discard!
    @card.reload
    assert_operator @card.score, :<, best
    assert_equal "Planilha", @card.best_solution.title
    @solution.restore!
    assert_equal best, @card.reload.score
  end

  test "remover e restaurar de novo não duplica o histórico" do
    @solution.discard!
    @solution.discard!
    @solution.restore!
    @solution.restore!
    assert_equal %w[idea.removed idea.restored], @card.activity_logs.where(what: %w[idea.removed idea.restored]).reorder(:seq).pluck(:what)
  end

  test "ideia em uso não sai da lista" do
    @solution.use!
    assert_raises(ActiveRecord::RecordInvalid) { @solution.discard! }
    assert_not @solution.reload.discarded?
    assert_not_includes @card.activity_logs.pluck(:what), "idea.removed"
  end

  test "usar a ideia cria a subtarefa com título, responsável, datas e a ideia de origem" do
    @solution.update!(starts_on: Date.current, due_on: Date.current + 4)
    sub = @solution.use!
    assert_equal [ "Canal único", @card.id, users(:two).id, Date.current, Date.current + 4, @solution.id ],
                 [ sub.title, sub.parent_id, sub.owner_id, sub.starts_on, sub.due_date, sub.solution_id ]
    assert @solution.reload.in_use
    assert_empty @card.reload.ideas, "a ideia sai da lista de ideias"
    assert_equal 9 * 8 * 7, sub.idea_score if @project.ice_mode == "produto"
    assert_includes @card.activity_logs.pluck(:what), "idea.used"
    assert_equal sub, @solution.use!, "usar de novo devolve a mesma subtarefa"
    assert @project.activity_intact?
  end

  test "cancelar a subtarefa devolve a ideia; reabrir volta a usar" do
    sub = @solution.use!
    sub.cancel!("Não deu")
    assert_not @solution.reload.in_use
    assert_equal [ @solution ], @card.reload.ideas
    sub.reopen!
    assert @solution.reload.in_use
    @solution.unuse!
    assert sub.reload.canceled?
    assert_equal %w[idea.used idea.returned idea.used idea.returned], @card.activity_logs.where(what: %w[idea.used idea.returned]).reorder(:seq).pluck(:what)
  end

  test "card apagado leva junto as ideias removidas" do
    @solution.discard!
    assert_difference -> { Solution.count } => -1 do
      @card.destroy!
    end
  end
end
