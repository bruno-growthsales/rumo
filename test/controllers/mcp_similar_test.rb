require "test_helper"

# MCP: find_similar e o aviso similar em create_task/create_many (só avisa, não impede).
class McpSimilarTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @project = build_project(admin: users(:one), lock_mode: "free")
    @card = @project.cards.create!(title: "Boletos vencem sem nenhum aviso", area: @project.areas.first)
    @alien = build_project(admin: users(:two))
    @alien.cards.create!(title: "Boletos vencem sem aviso", area: @alien.areas.first)
    _, @token = ApiToken.issue!(users(:one), "Claude")
  end

  def call_tool(name, args = {})
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/call", params: { name:, arguments: args } }.to_json,
                 headers: { "Authorization" => "Bearer #{@token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    result = JSON.parse(response.body)["result"]
    [ result["isError"], result["structuredContent"] || result["content"].first["text"] ]
  end

  test "find_similar acha no projeto e não olha projeto alheio" do
    error, data = call_tool("find_similar", project_id: @project.id, text: "Boletos vencem sem aviso")
    assert_not error
    hit = data["similar"].sole
    assert_equal [ @card.id, "idea" ], hit.values_at("id", "stage")
    assert_operator hit["similarity"], :>=, Card::SIMILAR_MIN
    assert_equal "title", hit["source"]

    error, message = call_tool("find_similar", project_id: @alien.id, text: "Boletos vencem sem aviso")
    assert error
    assert_match "not found", message
  end

  test "find_similar e create_task acham pelo sentido com IA ligada" do
    enable_embeddings!
    @project.update!(ai_enabled: true)
    lost = perform_enqueued_jobs { @project.cards.create!(title: "Pedidos somem no WhatsApp", area: @project.areas.first) }
    _, data = call_tool("find_similar", project_id: @project.id, text: "Perdemos encomendas no WhatsApp")
    assert_equal [ [ lost.id, "meaning" ] ], data["similar"].map { _1.values_at("id", "source") }

    _, task = call_tool("create_task", project_id: @project.id, title: "Perdemos encomendas no WhatsApp")
    assert_equal [ lost.id ], task["similar"].map { _1["id"] }
  end

  test "create_task cria mesmo assim e devolve similar" do
    error, task = call_tool("create_task", project_id: @project.id, title: "Boletos vencem sem aviso")
    assert_not error
    assert @project.cards.exists?(id: task["id"])
    assert_equal [ @card.id ], task["similar"].map { it["id"] }

    _, other = call_tool("create_task", project_id: @project.id, title: "Contratar fornecedor")
    assert_not other.key?("similar")
  end

  test "create_many devolve similar por item, sem contar o próprio lote" do
    error, data = call_tool("create_many", tasks: [
      { ref: "a", project_id: @project.id, title: "Boletos vencem sem aviso" },
      { parent_ref: "a", title: "Boletos vencem sem aviso prévio" },
      { project_id: @project.id, title: "Contratar fornecedor" }
    ])
    assert_not error
    first, child, third = data["tasks"]
    assert_equal [ @card.id ], first["similar"].map { it["id"] }
    assert_equal [ @card.id ], child["similar"].map { it["id"] }
    assert_not third.key?("similar")
  end

  test "find_similar aparece na lista de ferramentas" do
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json,
                 headers: { "Authorization" => "Bearer #{@token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    assert_includes JSON.parse(response.body)["result"]["tools"].map { it["name"] }, "find_similar"
  end
end
