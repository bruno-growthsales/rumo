require "test_helper"

class SolutionTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @card = planned_card(@project)
    @solution = @card.solutions.first
    @solution.steps.create!(title: "Configurar", assignee_ids: [ users(:two).id ])
  end

  test "remover esconde a solução sem perder passos e responsáveis" do
    @solution.discard!
    assert_empty @card.reload.solutions
    assert_equal [ @solution ], @card.discarded_solutions
    assert_equal "solution.removed", @card.activity_logs.reorder(:seq).last.what

    @solution.restore!
    sol = @card.reload.solutions.sole
    assert_equal [ users(:one) ], sol.assignees
    assert_equal [ [ "Configurar", [ users(:two).id ] ] ], sol.steps.map { [ _1.title, _1.assignee_ids ] }
    log = @card.activity_logs.reorder(:seq).last
    assert_equal [ "solution.restored", "Canal único", sol.id ], [ log.what, log.to_value, log.solution_id ]
    assert @project.activity_intact?
  end

  test "card apagado leva junto as soluções removidas" do
    @solution.discard!
    assert_difference -> { Solution.count } => -1, -> { Step.count } => -1 do
      @card.destroy!
    end
  end
end
