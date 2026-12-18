require "test_helper"

# MCP: acompanhamento da equipe (team_status) e atualização de status (post_status_update).
class McpTeamTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    @card.move_to!(2)
    Current.reset
    _, @token = ApiToken.issue!(users(:one), "Claude")
  end

  def call_tool(name, args = {}, token = @token)
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/call", params: { name:, arguments: args } }.to_json,
                 headers: { "Authorization" => "Bearer #{token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    result = JSON.parse(response.body)["result"]
    [ result["isError"], result["structuredContent"] || result["content"].first["text"] ]
  end

  test "posta status com origem mcp e aparece no team_status" do
    error, data = call_tool("post_status_update", { task_id: @card.id, health: "at_risk", note: "Falta aprovação" })
    assert_not error
    assert_equal "at_risk", data["status"]["health"]
    log = @project.activity_logs.reorder(:seq).last
    assert_equal [ "status.at_risk", "mcp" ], [ log.what, log.via ]

    error, data = call_tool("team_status", { project_id: @project.id })
    assert_not error
    ana = data["people"].find { it["user"]["name"] == "Ana Souza" }
    assert_equal [ @card.id ], ana["doing"].map { it["id"] }
    assert_equal "at_risk", ana["health"]["health"]
  end

  test "resumo de uma pessoa no período" do
    error, data = call_tool("team_status", { project_id: @project.id, person_id: users(:one).id, period: "week" })
    assert_not error
    assert_equal "week", data["period"]
    assert_equal [ @card.id ], data["doing"].map { it["id"] }
    error, message = call_tool("team_status", { project_id: @project.id, person_id: 0 })
    assert error
    assert_match "not a member", message
  end

  test "respeita permissões e projetos da pessoa" do
    other = @project.cards.create!(title: "Do Ana", area: @project.areas.first)
    other.update_columns(stage: Card.stages[:executing])
    _, token = ApiToken.issue!(users(:two), "Claude")
    error, _ = call_tool("post_status_update", { task_id: other.id, health: "on_track" }, token)
    assert error
    alien = build_project(admin: users(:two))
    error, message = call_tool("team_status", { project_id: alien.id })
    assert error
    assert_match "not found", message
    error, message = call_tool("post_status_update", { task_id: @card.id, health: "verde" })
    assert error
    assert_match "on_track", message
  end
end
