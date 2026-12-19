require "test_helper"

# Seletor "Priorização" do projeto, telas e MCP com o método do projeto.
class PrioritizationControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @card = @project.cards.create!(title: "Pedidos se perdem", area: @project.areas.first)
  end

  test "só quem administra troca o método; a troca entra no histórico com a origem" do
    sign_in_as users(:two)
    patch project_path(@project), params: { prioritization: "rice" }, headers: { "X-Rumo-Via" => "settings" }
    assert_equal "ice", @project.reload.prioritization

    sign_in_as users(:one)
    patch project_path(@project), params: { prioritization: "rice" }, headers: { "X-Rumo-Via" => "settings" }
    assert_equal "rice", @project.reload.prioritization
    log = @project.activity_logs.find_by!(what: "project.prioritization")
    assert_equal [ "ice", "rice", "settings", nil ], [ log.from_value, log.to_value, log.via, log.card_id ]

    patch project_path(@project), params: { prioritization: "kano" }, headers: { "X-Rumo-Via" => "settings" }
    assert_equal "rice", @project.reload.prioritization, "método desconhecido não entra"
  end

  test "a tela recebe o método, os cortes do RICE e os campos de nota da ideia" do
    @project.update!(prioritization: "rice")
    @card.add_solution!(title: "Canal único", impact: 8, confidence: 7, ease: 6, reach: 500, effort: 2)
    sign_in_as users(:one)
    get project_path(@project)
    project = inertia_props["project"]
    assert_equal [ "rice", { "method" => "rice", "mode" => @project.ice_mode, "cuts" => [ 1400.0, 1400.0 ] } ], project.values_at("prioritization", "prio")
    sol = project["cards"].find { it["id"] == @card.id }["solutions"].sole
    assert_equal [ [ 8, 7, 6 ], 500, 2.0 ], sol.values_at("ice", "reach", "effort")
  end

  test "a ideia aceita alcance e esforço pela interface" do
    sign_in_as users(:one)
    post card_solutions_path(@card), params: { solution: { title: "Canal único", impact: 8, confidence: 7, ease: 6, reach: 500, effort: "1.5" } }, headers: { "X-Rumo-Via" => "card" }
    assert_equal [ 500, 1.5 ], @card.solutions.sole.then { [ it.reach, it.effort.to_f ] }
  end

  test "MCP: list_projects informa o método e as ideias aceitam alcance e esforço" do
    @project.update!(prioritization: "rice")
    api = TaskApi.new(users(:one))
    Current.session = users(:one).sessions.create!
    assert_equal "rice", api.projects.find { it[:id] == @project.id }[:prioritization]
    idea = api.add_solution(task_id: @card.id, title: "Canal único", impact: 8, confidence: 7, reach: 500, effort: 2)
    assert_equal [ 500, 2.0, 1400.0, "start" ], idea.values_at(:reach, :effort, :score, :decision)
    idea = api.update_solution(id: idea[:id], effort: 4)
    assert_equal 700.0, idea[:score]
    assert_equal [ "rice", 700.0, "start" ], api.task(@card.id).values_at(:prioritization, :score, :decision)
  end

  test "a tela recebe os campos do WSJF e do MoSCoW, e a interface aceita os dois" do
    @project.update!(prioritization: "wsjf")
    sign_in_as users(:one)
    post card_solutions_path(@card), params: { solution: { title: "Canal único", impact: 8, urgency: 6, risk_reduction: 3, effort: "2", moscow: "should" } }, headers: { "X-Rumo-Via" => "card" }
    sol = @card.solutions.sole
    assert_equal [ 6, 3, "should", 8.5 ], [ sol.urgency, sol.risk_reduction, sol.moscow, sol.score ]
    get project_path(@project)
    data = inertia_props["project"]["cards"].find { it["id"] == @card.id }["solutions"].sole
    assert_equal [ 6, 3, "should", 2.0 ], data.values_at("urgency", "riskReduction", "moscow", "effort")

    post card_solutions_path(@card), params: { solution: { title: "Outra", moscow: "talvez" } }, headers: { "X-Rumo-Via" => "card" }
    assert_equal 1, @card.solutions.count, "categoria desconhecida não entra"
  end

  test "MCP: as ideias aceitam urgência, redução de risco e categoria" do
    api = TaskApi.new(users(:one))
    Current.session = users(:one).sessions.create!
    @project.update!(prioritization: "wsjf")
    idea = api.add_solution(task_id: @card.id, title: "Canal único", impact: 8, urgency: 6, risk_reduction: 3, effort: 2)
    assert_equal [ 6, 3, 8.5, "start" ], idea.values_at(:urgency, :risk_reduction, :score, :decision)
    assert_equal "wsjf", api.projects.find { it[:id] == @project.id }[:prioritization]

    @project.update!(prioritization: "moscow")
    idea = api.update_solution(id: idea[:id], moscow: "wont")
    assert_equal [ "wont", 1, "skip" ], idea.values_at(:moscow, :score, :decision)
    api.add_solution(task_id: @card.id, title: "Atendimento", moscow: "must")
    assert_equal [ "moscow", "must", "start" ], api.task(@card.id).values_at(:prioritization, :moscow, :decision)
    assert_raises(ActiveRecord::RecordInvalid) { api.update_solution(id: idea[:id], moscow: "talvez") }
  end
end
