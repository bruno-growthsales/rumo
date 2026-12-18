require "test_helper"

# MCP: 5 Porquês (add_why, update_why, remove_why, set_root_cause), get_task e a trava em move_task.
class McpWhysTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one))
    @project.update!(require_root_cause: true)
    @card = @project.cards.create!(title: "Pedidos se perdem", impact: "Nenhum perdido", area: @project.areas.first)
    @card.solutions.create!(title: "Canal único", impact: 9, confidence: 8, ease: 7)
    _, @token = ApiToken.issue!(users(:one), "Claude")
  end

  def call_tool(name, args = {})
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/call", params: { name:, arguments: args } }.to_json,
                 headers: { "Authorization" => "Bearer #{@token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    result = JSON.parse(response.body)["result"]
    [ result["isError"], result["structuredContent"] || result["content"].first["text"] ]
  end

  test "move_task informa a trava e os porquês resolvem" do
    error, data = call_tool("move_task", id: @card.id, stage: "planning")
    assert_not error
    assert_not data["moved"]
    assert_includes data["missing"], I18n.t("req.root_cause")

    _, first = call_tool("add_why", task_id: @card.id, body: "Ninguém confere a caixa")
    _, second = call_tool("add_why", task_id: @card.id, body: "Não há dono do canal")
    assert_equal "Não há dono do canal", second["root_cause"]
    error, data = call_tool("update_why", id: first["id"], body: "Ninguém confere a caixa de entrada")
    assert_not error
    _, data = call_tool("set_root_cause", id: first["id"])
    assert_equal "Ninguém confere a caixa de entrada", data["root_cause"]
    _, data = call_tool("remove_why", id: second["id"])
    assert data["removed"]

    _, task = call_tool("get_task", id: @card.id)
    assert_equal [ "Ninguém confere a caixa de entrada" ], task["whys"].map { it["body"] }
    assert task["root_cause"]["marked"]
    _, data = call_tool("move_task", id: @card.id, stage: "planning")
    assert data["moved"]
    assert_equal %w[mcp], @card.activity_logs.where("what LIKE 'why.%' OR what = 'field.root_cause'").distinct.pluck(:via)
    assert @project.activity_intact?
  end

  test "limite e fluxo de tarefas voltam como erro" do
    5.times { |i| call_tool("add_why", task_id: @card.id, body: "Motivo #{i}") }
    error, message = call_tool("add_why", task_id: @card.id, body: "Sexto")
    assert error
    assert_match "5", message
    @project.update!(flow: "tasks")
    error, message = call_tool("add_why", task_id: @card.id, body: "Outro")
    assert error
    assert_match "problems flow", message
  end
end
