require "test_helper"

# MCP do tempo: cronômetro e relatório tirado do histórico, sob as permissões da pessoa.
class McpTimeTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), lock_mode: "free")
    @card = @project.cards.create!(title: "Pedidos se perdem", area: @project.areas.first)
    @other = @project.cards.create!(title: "Notas atrasam", area: @project.areas.first)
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

  test "liga, troca e para o cronômetro com origem mcp" do
    error, data = call_tool("start_timer", task_id: @card.id, note: "Mapeando")
    assert_not error
    assert_equal @card.id, data["running"]["task_id"]
    _, data = call_tool("start_timer", task_id: @other.id)
    assert_equal @card.id, data["stopped"]["task_id"]
    assert_equal "mcp", TimeEntry.find(data["running"]["id"]).via
    _, data = call_tool("stop_timer")
    assert_equal @other.id, data["stopped"]["task_id"]
    error, message = call_tool("stop_timer")
    assert error
    assert_match "no timer", message
  end

  test "não liga cronômetro em tarefa alheia" do
    error, message = call_tool("start_timer", task_id: @secret.id)
    assert error
    assert_match "not found", message
  end

  test "relatório de tempo por projeto, período e pessoa" do
    travel_to(10.days.ago) { @card.move_to!(2) }
    travel_to(4.days.ago) { @card.move_to!(4) }
    @card.update!(owner: users(:one))
    error, data = call_tool("get_time_report", project_ids: [ @project.id ], from: 30.days.ago.to_date.iso8601)
    assert_not error
    assert_equal [ @project.id ], data["projects"].map { it["id"] }
    assert_equal 1, data["lead_time"]["cards"]
    assert_equal 6.0, data["cycle_time"]["avg_days"]
    assert_equal %w[idea planning executing measuring], data["stages"].map { it["key"] }

    _, data = call_tool("get_time_report", person_id: users(:one).id)
    assert_equal [ users(:one).id ], data["people"].map { it["id"] }

    error, message = call_tool("get_time_report", from: "ontem")
    assert error
    assert_match "YYYY-MM-DD", message
    error, _ = call_tool("get_time_report", project_ids: [ @alien.id ])
    assert error
  end

  test "estimativa pelo update_task" do
    error, data = call_tool("update_task", id: @card.id, estimate_hours: 5)
    assert_not error
    assert_equal 5, @card.reload.estimate_hours
    assert data["fields"].key?("estimate_hours")
  end
end
