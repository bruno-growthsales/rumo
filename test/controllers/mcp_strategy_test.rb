require "test_helper"

# Ferramentas de metas no MCP: ler, criar como proposta, ligar iniciativa, aceitar e desfazer lote.
class McpStrategyTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one))
    @card = @project.cards.create!(title: "Lembrete de reunião", area: @project.areas.first)
    @alien = build_project(admin: users(:two))
    @secret = @alien.cards.create!(title: "Segredo alheio", area: @alien.areas.first)
    users(:one).update!(strategist: true)
    _, @token = ApiToken.issue!(users(:one), "Claude")
    Current.reset
  end

  def call_tool(name, token: @token, **args)
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/call", params: { name:, arguments: args } }.to_json,
                 headers: { "Authorization" => "Bearer #{token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    result = JSON.parse(response.body)["result"]
    [ result["isError"], result["structuredContent"] || result["content"].first["text"] ]
  end

  test "lista as ferramentas de metas e explica nas instruções" do
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json,
                 headers: { "Authorization" => "Bearer #{@token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    names = JSON.parse(response.body)["result"]["tools"].map { it["name"] }
    assert_empty %w[list_objectives get_objective create_objective create_metric record_metric link_initiative accept_proposed undo_batch] - names
    assert_match "batch_id", RumoMcp::INSTRUCTIONS
  end

  test "a IA propõe um lote, liga iniciativa, lança leitura e o lote é aceito" do
    error, o = call_tool("create_objective", title: "1.000 clientes pagantes até dez/2027", pillar: "Crescimento", due_on: "2027-12-31", proposed: true, batch_id: "ia-1")
    assert_not error
    assert o["proposed"]
    assert_equal "Crescimento", o["pillar"]["name"]
    _, m = call_tool("create_metric", objective_id: o["id"], name: "Clientes pagantes", start_value: 320, target_value: 1000, proposed: true, batch_id: "ia-1")
    assert_equal "2027-12-31", m["due_on"]
    _, lever = call_tool("create_metric", parent_id: m["id"], name: "Presença nas reuniões", target_value: 90, unit: "%", proposed: true, batch_id: "ia-1")

    error, link = call_tool("link_initiative", card_id: @card.id, metric_id: lever["id"], proposed: true, batch_id: "ia-1")
    assert_not error
    assert_equal @card.id, link["card_id"]
    error, message = call_tool("link_initiative", card_id: @secret.id, metric_id: lever["id"])
    assert error
    assert_match "not found", message

    error, r = call_tool("record_metric", metric_name: "clientes pagantes", value: 410, date: Date.current.iso8601)
    assert_not error
    assert_equal 410.0, r["metric"]["current_value"]
    assert_equal "mcp", MetricReading.last.via

    _, panel = call_tool("get_objective", id: o["id"])
    assert_equal 590.0, panel["metrics"].first["remaining"]
    assert_equal [ @card.id ], panel["metrics"].last["initiatives"].map { it["card_id"] }
    assert_empty panel["idle_levers"]

    _, list = call_tool("list_objectives")
    assert_equal [ "ia-1" ], list["pending_batches"].map { it["batch_id"] }
    _, accepted = call_tool("accept_proposed", batch_id: "ia-1")
    assert_equal 4, accepted["accepted"]
    assert_equal 0, Objective.proposed.count + Metric.proposed.count + CardMetric.proposed.count
    assert_equal "mcp", StrategyLog.last.via
  end

  test "desfazer lote remove só o que ainda é proposta" do
    _, o = call_tool("create_objective", title: "Margem de 30%", proposed: true, batch_id: "ia-2")
    _, kept = call_tool("create_objective", title: "NPS 70", proposed: true, batch_id: "ia-2")
    call_tool("accept_proposed", objective_ids: [ kept["id"] ])
    error, result = call_tool("undo_batch", batch_id: "ia-2")
    assert_not error
    assert_equal 1, result["removed"]
    assert_not Objective.exists?(o["id"])
    assert Objective.exists?(kept["id"])
  end

  test "sem a marca de strategist, só lê" do
    users(:one).update!(strategist: false)
    error, = call_tool("list_objectives")
    assert_not error
    error, message = call_tool("create_objective", title: "Nada")
    assert error
    assert_match I18n.t("flash.denied", locale: :"pt-BR"), message
  end

  test "muda prazo do objetivo e da métrica, com histórico de origem mcp" do
    _, o = call_tool("create_objective", title: "1.000 clientes pagantes")
    _, m = call_tool("create_metric", objective_id: o["id"], name: "Clientes pagantes", target_value: 1000)
    error, changed = call_tool("update_objective", id: o["id"], due_on: "2027-12-31")
    assert_not error
    assert_equal "2027-12-31", changed["due_on"]
    error, metric = call_tool("update_metric", id: m["id"], due_on: "2027-12-31", target_value: 1200)
    assert_not error
    assert_equal "2027-12-31", metric["due_on"]
    assert_equal 1200.0, metric["target_value"].to_f
    assert_equal "mcp", StrategyLog.last.via

    error, message = call_tool("update_objective", id: o["id"])
    assert error
    assert_match "nothing to update", message
  end

  test "sem a marca de strategist, não muda objetivo nem métrica" do
    _, o = call_tool("create_objective", title: "NPS 70")
    users(:one).update!(strategist: false)
    error, message = call_tool("update_objective", id: o["id"], due_on: "2027-12-31")
    assert error
    assert_match I18n.t("flash.denied", locale: :"pt-BR"), message
    assert_nil o.then { Objective.find(it["id"]).due_on }
  end

  test "parâmetro desconhecido volta como erro legível, não erro interno" do
    error, message = call_tool("list_tasks", project_id: 1)
    assert error
    assert_match "Invalid arguments", message
  end
end
