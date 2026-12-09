require "test_helper"

class SolutionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    @sol = @card.solutions.first
    Current.reset
  end

  test "mudar um prazo que já existia conta como remarcação no payload" do
    sign_in_as users(:one)
    2.times { |i| patch solution_path(@sol), params: { solution: { due_on: Date.current + 10 + i } }, headers: { "X-Rumo-Via" => "do" } }
    patch solution_path(@sol), params: { solution: { title: "Canal único e claro" } }, headers: { "X-Rumo-Via" => "do" }

    get project_path(@project, view: "fazer")
    sol = inertia_props["project"]["cards"].flat_map { |c| c["solutions"] }.find { |s| s["id"] == @sol.id }
    assert_equal 2, sol["dueMoved"]
  end
end
