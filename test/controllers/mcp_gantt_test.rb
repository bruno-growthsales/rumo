require "test_helper"

# MCP: get_gantt (cronograma, caminho crítico, conflitos), set_dates com push_dependents
# e get_journey (linha do tempo do objetivo).
class McpGanttTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two), lock_mode: "free")
    as users(:one)
    @d = Date.new(2027, 1, 4)
    area = @project.areas.first
    @a = @project.cards.create!(title: "Contratar fornecedor", area:, starts_on: @d, due_date: @d + 4)
    @b = @project.cards.create!(title: "Implantar sistema", area:, starts_on: @d + 3, due_date: @d + 7)
    @undated = @project.cards.create!(title: "Sem data", area:)
    @a.link_to!(@b, kind: "blocks", lag_days: 1)
    # Fora de Ideia: colaborador só edita o card em que participa.
    [ @a, @b ].each { it.update_columns(stage: Card.stages[:planning]) }
    Current.reset
    _, @token = ApiToken.issue!(users(:one), "Claude")
  end

  def call_tool(name, args = {}, token = @token)
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/call", params: { name:, arguments: args } }.to_json,
                 headers: { "Authorization" => "Bearer #{token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    result = JSON.parse(response.body)["result"]
    [ result["isError"], result["structuredContent"] || result["content"].first["text"] ]
  end

  test "get_gantt mostra datas, dependências, caminho crítico e conflitos" do
    error, data = call_tool("get_gantt", { project_id: @project.id })
    assert_not error
    assert_equal [ { "from" => @a.id, "to" => @b.id, "type" => "fs", "lag_days" => 1 } ], data["dependencies"].map { it.except("id") }
    assert_equal [ { "id" => @b.id, "starts_on" => (@d + 6).iso8601, "due_date" => (@d + 10).iso8601 } ], data["conflicts"]
    assert_nil data["tasks"].find { it["id"] == @undated.id }["starts_on"]
    assert_equal [ @a.id, @b.id ], data["critical_path"]

    error, message = call_tool("get_gantt", { project_id: build_project(admin: users(:two)).id })
    assert error
    assert_match "not found", message
  end

  test "set_dates com push_dependents resolve o conflito, com origem mcp" do
    error, data = call_tool("set_dates", { items: [ { id: @a.id, due_date: (@d + 5).iso8601 } ], push_dependents: true })
    assert_not error
    assert_equal [ @b.id ], data["pushed"].map { it["id"] }
    assert_equal [ @d + 7, @d + 11 ], [ @b.reload.starts_on, @b.due_date ]
    assert_equal "mcp", @b.activity_logs.find_by!(what: "field.starts_on").via
    _, data = call_tool("get_gantt", { project_id: @project.id })
    assert_empty data["conflicts"]

    # Sem a opção, nada além do pedido muda (como antes).
    _, data = call_tool("set_dates", { items: [ { id: @a.id, due_date: (@d + 9).iso8601 } ] })
    assert_empty data["pushed"]
    assert_equal @d + 7, @b.reload.starts_on
  end

  test "push recusa tudo se a sucessora não é editável" do
    @a.update_columns(owner_id: users(:two).id)
    _, token = ApiToken.issue!(users(:two), "Claude")
    error, message = call_tool("set_dates", { items: [ { id: @a.id, due_date: (@d + 6).iso8601 } ], push_dependents: true }, token)
    assert error
    assert_match "Implantar sistema", message
    assert_equal @d + 4, @a.reload.due_date
  end

  test "get_journey traz a linha do tempo do objetivo" do
    as users(:one)
    objective = Objective.create!(title: "1.000 clientes pagantes")
    metric = objective.metrics.create!(name: "Clientes pagantes", start_value: 0, target_value: 1000)
    CardMetric.create!(card: @a, metric:)
    metric.record!(value: 15)
    Current.reset
    error, data = call_tool("get_journey", { id: objective.id })
    assert_not error
    assert_equal 15.0, data["events"].find { it["type"] == "reading" }["value"]
    assert_equal "created", data["events"].find { it["type"] == "card" }["milestone"]
    error, _ = call_tool("get_journey", { id: 0 })
    assert error
  end
end
