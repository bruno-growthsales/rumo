require "test_helper"

class SolutionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), leitor: users(:two))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    @solution = @card.solutions.first
    @solution.steps.create!(title: "Configurar", assignee_ids: [ users(:one).id ])
    Current.reset
  end

  test "remover manda o aviso com desfazer, e restaurar traz passos e responsáveis" do
    sign_in_as users(:one)
    delete solution_path(@solution), headers: { "X-Rumo-Via" => "board" }
    assert_empty @card.reload.solutions
    assert_equal({ "solutionId" => @solution.id, "message" => "Solução removida" }, flash.inertia[:removed].stringify_keys)

    post restore_solution_path(@solution), headers: { "X-Rumo-Via" => "board" }
    sol = @card.reload.solutions.sole
    assert_equal [ users(:one) ], sol.steps.sole.assignees
    assert_equal %w[solution.removed solution.restored], @card.activity_logs.order(:seq).last(2).map(&:what)
    assert_equal %w[board board], @card.activity_logs.order(:seq).last(2).map(&:via)
    assert @project.activity_intact?
  end

  test "solução removida não aceita edição nem segunda remoção" do
    sign_in_as users(:one)
    @solution.discard!
    patch solution_path(@solution), params: { solution: { title: "Outro" } }
    assert_response :not_found
    delete solution_path(@solution)
    assert_response :not_found
  end

  test "ativa não é restaurada de novo" do
    sign_in_as users(:one)
    post restore_solution_path(@solution)
    assert_response :not_found
  end

  test "leitor não remove nem restaura" do
    sign_in_as users(:two)
    delete solution_path(@solution)
    assert_not @solution.reload.discarded?
    @solution.discard!
    post restore_solution_path(@solution)
    assert @solution.reload.discarded?
  end

  test "busca não mostra solução removida" do
    sign_in_as users(:one)
    @solution.discard!
    get search_path(q: "Canal"), as: :json
    assert_not_includes response.body, "Canal único"
  end
end
