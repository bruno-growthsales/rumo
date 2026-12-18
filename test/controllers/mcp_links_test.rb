require "test_helper"

# MCP: link_tasks, unlink_tasks e o que get_task mostra das dependências.
class McpLinksTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one))
    @area = @project.areas.first
    @a = @project.cards.create!(title: "Contratar fornecedor", area: @area, starts_on: Date.new(2027, 3, 1), due_date: Date.new(2027, 3, 5))
    @b = @project.cards.create!(title: "Implantar sistema", area: @area)
    @alien = build_project(admin: users(:two))
    @secret = @alien.cards.create!(title: "Segredo alheio", area: @alien.areas.first)
    _, @token = ApiToken.issue!(users(:one), "Claude")
  end

  def call_tool(name, args = {})
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/call", params: { name:, arguments: args } }.to_json,
                 headers: { "Authorization" => "Bearer #{@token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    result = JSON.parse(response.body)["result"]
    [ result["isError"], result["structuredContent"] || result["content"].first["text"] ]
  end

  test "lista as ferramentas novas" do
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json,
                 headers: { "Authorization" => "Bearer #{@token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    names = JSON.parse(response.body)["result"]["tools"].map { it["name"] }
    assert_includes names, "link_tasks"
    assert_includes names, "unlink_tasks"
  end

  test "liga, get_task mostra ligação, bloqueio e datas mais cedo, e desliga" do
    error, data = call_tool("link_tasks", from_id: @a.id, to_id: @b.id, type: "fs", lag_days: 2)
    assert_not error, data
    assert_equal [ @a.id ], data["to_blocked_by"]
    assert_equal "mcp", @b.activity_logs.find_by!(what: "link.created").via

    _, task = call_tool("get_task", id: @b.id)
    assert_equal [ @a.id ], task["blocked_by_ids"]
    assert_equal "blocked_by", task["links"].first["link"]
    assert_equal @a.title, task["blocked_by"].first["task"]["title"]
    assert_equal "2027-03-08", task["earliest"]["starts_on"]

    error, data = call_tool("unlink_tasks", from_id: @b.id, to_id: @a.id)
    assert_not error, data
    assert_not @b.reload.blocked?
  end

  test "erros: ciclo, tipo inválido e tarefa de projeto alheio" do
    call_tool("link_tasks", from_id: @a.id, to_id: @b.id)
    error, message = call_tool("link_tasks", from_id: @b.id, to_id: @a.id, kind: "relates")
    assert error
    assert_match "já está ligado", message
    error, message = call_tool("link_tasks", from_id: @a.id, to_id: @b.id, type: "xx")
    assert error
    assert_match "fs", message
    error, message = call_tool("link_tasks", from_id: @a.id, to_id: @secret.id)
    assert error
    assert_match "not found", message
    c = @project.cards.create!(title: "Treinar", area: @area)
    call_tool("link_tasks", from_id: @b.id, to_id: c.id)
    error, message = call_tool("link_tasks", from_id: c.id, to_id: @a.id)
    assert error
    assert_match "ciclo", message
  end

  test "move_task em trava não passa de Planejamento com predecessora aberta" do
    Current.session = users(:one).sessions.create!
    card = planned_card(@project)
    Current.reset
    call_tool("link_tasks", from_id: @a.id, to_id: card.id)
    _, data = call_tool("move_task", id: card.id, stage: "executing")
    assert_not data["reached_target"]
    assert_equal [ I18n.t("req.blocked_by", locale: :"pt-BR") ], data["missing"]
  end
end
