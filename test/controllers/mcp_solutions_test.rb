require "test_helper"

# MCP: remove_solution e restore_solution, com as mesmas regras da interface.
class McpSolutionsTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), leitor: users(:two))
    @card = @project.cards.create!(title: "Pedidos se perdem", impact: "Nenhum perdido", area: @project.areas.first)
    @solution = @card.solutions.create!(title: "Canal único", impact: 9, confidence: 8, ease: 7, reach: 500, effort: 2, position: 0)
    @solution.assignments.create!(user: users(:one))
    _, @token = ApiToken.issue!(users(:one), "Claude")
  end

  def call_tool(name, token: @token, **args)
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/call", params: { name:, arguments: args } }.to_json,
                 headers: { "Authorization" => "Bearer #{token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    result = JSON.parse(response.body)["result"]
    [ result["isError"], result["structuredContent"] || result["content"].first["text"] ]
  end

  test "remove e restaura com notas e responsáveis, com origem mcp" do
    error, data = call_tool("remove_solution", id: @solution.id)
    assert_not error, data
    assert data["removed"]
    _, task = call_tool("get_task", id: @card.id)
    assert_empty task["ideas"]

    error, message = call_tool("update_solution", id: @solution.id, title: "Outro")
    assert error
    assert_match "not found", message

    error, idea = call_tool("restore_solution", id: @solution.id)
    assert_not error, idea
    assert_equal [ "Canal único", 500, 2.0, [ users(:one).id ] ], [ idea["title"], @solution.reload.reach, @solution.effort.to_f, idea["assignees"].map { it["id"] } ]
    _, task = call_tool("get_task", id: @card.id)
    assert_equal [ @solution.id ], task["ideas"].map { it["id"] }

    logs = @card.activity_logs.reorder(:seq).last(2)
    assert_equal [ %w[idea.removed mcp], %w[idea.restored mcp] ], logs.map { [ it.what, it.via ] }
    assert @project.activity_intact?

    error, message = call_tool("restore_solution", id: @solution.id)
    assert error
    assert_match "not found", message
  end

  test "ideia em uso não sai" do
    _, used = call_tool("use_idea", id: @solution.id)
    assert used["id"]
    error, message = call_tool("remove_solution", id: @solution.id)
    assert error
    assert_match I18n.t("activerecord.errors.models.solution.attributes.base.in_use"), message
    assert_not @solution.reload.discarded?
  end

  test "leitor não remove nem restaura" do
    _, token = ApiToken.issue!(users(:two), "Claude")
    error, _ = call_tool("remove_solution", id: @solution.id, token:)
    assert error
    assert_not @solution.reload.discarded?
    as(users(:one)) && @solution.discard!
    error, _ = call_tool("restore_solution", id: @solution.id, token:)
    assert error
    assert @solution.reload.discarded?
  end
end
