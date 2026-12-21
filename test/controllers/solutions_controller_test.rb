require "test_helper"

class SolutionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), leitor: users(:two))
    Current.session = users(:one).sessions.create!
    @card = @project.cards.create!(title: "Pedidos se perdem", impact: "Nenhum perdido", area: @project.areas.first)
    @solution = @card.add_solution!(title: "Canal único", impact: 9, confidence: 8, ease: 7, assignee_ids: [ users(:one).id ])
    Current.reset
  end

  test "remover manda o aviso com desfazer, e restaurar traz os responsáveis" do
    sign_in_as users(:one)
    delete solution_path(@solution), headers: { "X-Rumo-Via" => "board" }
    assert_empty @card.reload.solutions
    assert_equal({ "solutionId" => @solution.id, "message" => "Ideia removida" }, flash.inertia[:removed].stringify_keys)

    post restore_solution_path(@solution), headers: { "X-Rumo-Via" => "board" }
    sol = @card.reload.solutions.sole
    assert_equal [ users(:one) ], sol.assignees
    assert_equal %w[idea.removed idea.restored], @card.activity_logs.order(:seq).last(2).map(&:what)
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

  test "quem não é do projeto não remove nem restaura" do
    @project.memberships.find_by(user: users(:two)).destroy!
    sign_in_as users(:two)
    delete solution_path(@solution)
    assert_response :not_found
    @solution.discard!
    post restore_solution_path(@solution)
    assert_response :not_found
    assert @solution.reload.discarded?
  end

  test "ideia em uso não é removida" do
    as(users(:one)) && @solution.use!
    Current.reset
    sign_in_as users(:one)
    delete solution_path(@solution), headers: { "X-Rumo-Via" => "card" }
    assert_not @solution.reload.discarded?
    assert_not_includes @card.activity_logs.pluck(:what), "idea.removed"
  end

  test "busca não mostra solução removida" do
    sign_in_as users(:one)
    @solution.discard!
    get search_path(q: "Canal"), as: :json
    assert_not_includes response.body, "Canal único"
  end

  test "usar a ideia cria a subtarefa, com a origem no histórico" do
    sign_in_as users(:one)
    post use_solution_path(@solution), headers: { "X-Rumo-Via" => "decide" }
    sub = @card.children.sole
    assert_equal [ "Canal único", @solution.id, users(:one).id ], [ sub.title, sub.solution_id, sub.owner_id ]
    assert_equal %w[created child.created idea.used], ActivityLog.where(project: @project).order(:seq).last(3).map(&:what)
    assert_equal %w[decide], ActivityLog.where(project: @project).order(:seq).last(3).map(&:via).uniq
    get project_path(@project)
    assert inertia_props["project"]["cards"].find { it["id"] == @card.id }["solutions"].sole["inUse"]
  end

  test "leitor não usa ideia" do
    sign_in_as users(:two)
    post use_solution_path(@solution)
    assert_empty @card.reload.children
  end
end
