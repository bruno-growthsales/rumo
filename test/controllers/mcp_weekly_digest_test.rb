require "test_helper"

# MCP: get_weekly_digest devolve o mesmo resumo do e-mail de segunda, estruturado.
class McpWeeklyDigestTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    @card.move_to!(2)
    objective = Objective.create!(title: "1.000 clientes pagantes", due_on: Date.current + 365)
    metric = objective.metrics.create!(name: "Clientes pagantes", start_value: 0, target_value: 1000, due_on: Date.current + 365)
    metric.record!(value: 200, on: Date.current)
    Current.reset
    _, @token = ApiToken.issue!(users(:one), "Claude")
  end

  def call_tool(name, args = {}, token = @token)
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/call", params: { name:, arguments: args } }.to_json,
                 headers: { "Authorization" => "Bearer #{token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    result = JSON.parse(response.body)["result"]
    [ result["isError"], result["structuredContent"] || result["content"].first["text"] ]
  end

  test "sem pessoa, o resumo de quem chama, com links e metas" do
    error, data = call_tool("get_weekly_digest")
    assert_not error, data
    assert_equal users(:one).id, data["user"]["id"]
    assert_equal [ @card.id ], data["doing"].map { it["id"] }
    assert_match %r{/projects/#{@project.id}\?card=#{@card.id}\z}, data["doing"].first["url"]
    goal = data["goals"].first
    assert_equal "1.000 clientes pagantes", goal["title"]
    assert_equal 200.0, goal["metrics"].first["current_value"]
    assert goal["metrics"].first.key?("required_pace")
    assert_equal false, data["empty"]
  end

  test "de outra pessoa só nos projetos em comum; quem está fora não aparece" do
    # Projeto só do Caio: o card dele lá não sai para quem não está no projeto.
    own = build_project(admin: users(:two))
    secret = own.cards.create!(title: "Segredo", area: own.areas.first, owner: users(:two))
    secret.update_columns(stage: Card.stages[:executing])
    _, mine = ApiToken.issue!(users(:two), "Claude")
    assert_equal [ secret.id ], call_tool("get_weekly_digest", {}, mine).last["doing"].map { it["id"] }

    error, data = call_tool("get_weekly_digest", { person_id: users(:two).id })
    assert_not error, data
    assert_equal users(:two).id, data["user"]["id"]
    assert_empty data["doing"]

    stranger = User.create!(name: "Fora", email_address: "fora@example.com", password: "password123")
    build_project(admin: stranger)
    error, message = call_tool("get_weekly_digest", { person_id: stranger.id })
    assert error
    assert_match "not a member", message
  end

  test "aparece na lista de ferramentas" do
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json,
                 headers: { "Authorization" => "Bearer #{@token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    assert_includes JSON.parse(response.body)["result"]["tools"].map { it["name"] }, "get_weekly_digest"
  end
end
