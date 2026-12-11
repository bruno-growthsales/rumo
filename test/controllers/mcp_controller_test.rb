require "test_helper"

# MCP: token pessoal, ferramentas sob as permissões da pessoa e histórico com origem "mcp".
class McpControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one))
    @card = @project.cards.create!(title: "Pedidos se perdem", area: @project.areas.first)
    @alien = build_project(admin: users(:two))
    @secret = @alien.cards.create!(title: "Segredo alheio", area: @alien.areas.first)
    _, @token = ApiToken.issue!(users(:one), "Claude")
  end

  def rpc(method, params = {}, token: @token)
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method:, params: }.to_json,
                 headers: { "Authorization" => "Bearer #{token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    JSON.parse(response.body) if response.successful?
  end

  def call_tool(name, args = {})
    result = rpc("tools/call", { name:, arguments: args })["result"]
    [ result["isError"], result["structuredContent"] || result["content"].first["text"] ]
  end

  test "sem token válido não entra" do
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json, headers: { "Content-Type" => "application/json" }
    assert_response :unauthorized
    rpc("tools/list", token: "rumo_errado")
    assert_response :unauthorized
  end

  test "aceita o initialize de um cliente MCP" do
    result = rpc("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "teste", version: "1" } })["result"]
    assert_equal "rumo", result["serverInfo"]["name"]
    assert_match "stages", result["instructions"]
  end

  test "lista as ferramentas" do
    names = rpc("tools/list")["result"]["tools"].map { |t| t["name"] }
    assert_includes names, "list_tasks"
    assert_includes names, "move_task"
    assert_includes names, "analyze"
  end

  test "consulta só os projetos da pessoa" do
    error, data = call_tool("list_tasks")
    assert_not error
    assert_equal [ @card.id ], data["tasks"].map { |t| t["id"] }
    error, message = call_tool("get_task", id: @secret.id)
    assert error
    assert_match "not found", message
  end

  test "lista os projetos da pessoa num objeto" do
    error, data = call_tool("list_projects")
    assert_not error
    assert_kind_of Hash, data
    assert_equal [ @project.id ], data["projects"].map { |p| p["id"] }
  end

  test "toda resposta estruturada é um objeto" do
    { "list_projects" => {}, "list_tasks" => {}, "analyze" => {}, "get_task" => { id: @card.id } }.each do |name, args|
      result = rpc("tools/call", { name:, arguments: args })["result"]
      assert_kind_of Hash, result["structuredContent"], name
    end
  end

  test "ação grava no histórico com origem mcp" do
    error, data = call_tool("create_task", project_id: @project.id, title: "Ligar para o fornecedor", first_subtask: "Mandar e-mail")
    assert_not error, data
    card = Card.find(data["id"])
    assert_equal users(:one), card.creator
    assert_equal [ "mcp" ], card.activity_logs.pluck(:via).uniq
    assert @project.activity_intact?
  end

  test "mover respeita as travas e conta o que falta" do
    error, data = call_tool("move_task", id: @card.id, stage: "planning")
    assert_not error
    assert_not data["reached_target"]
    assert data["missing"].any?
  end

  test "leitor não age" do
    @alien.memberships.create!(user: users(:one), role: "leitor", accepted_at: Time.current)
    error, message = call_tool("update_task", id: @secret.id, title: "Mudou")
    assert error
    assert_equal I18n.t("flash.denied", locale: "pt-BR"), message
    assert_equal "Segredo alheio", @secret.reload.title
  end

  test "análise traz números por projeto" do
    error, data = call_tool("analyze")
    assert_not error
    assert_equal 1, data["total"]["open"]
    assert_equal [ @project.id ], data["projects"].map { |p| p["id"] }
  end

  test "área que não existe volta como erro da ferramenta" do
    error, message = call_tool("update_task", id: @card.id, area_id: 999_999)
    assert error
    assert_equal "Área de outro projeto", message
    error, = call_tool("create_task", project_id: @project.id, title: "Nova", area_id: 999_999)
    assert error
  end
end
