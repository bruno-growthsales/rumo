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

  test "aviso: move_task pede reason para pular e aceita com ela" do
    @project.update!(lock_mode: "warn")
    error, message = call_tool("move_task", id: @card.id, stage: "executing")
    assert error
    assert_match "reason", message
    assert @card.reload.idea?

    error, data = call_tool("move_task", id: @card.id, stage: "executing", reason: "Pedido da diretoria")
    assert_not error, data
    assert data["reached_target"]
    assert data["skipped"].any?
    assert_equal "Pedido da diretoria", @card.activity_logs.find_by!(what: "stage.skip").to_value
  end

  test "create_task nasce na etapa pedida e com ICE do card" do
    @project.update!(lock_mode: "free")
    error, data = call_tool("create_task", project_id: @project.id, title: "Já em medição", stage: "measuring", ice_enabled: false)
    assert_not error, data
    assert_equal "measuring", data["stage"]["key"]
    assert_equal false, data["ice_enabled"]
    assert_equal false, data["fields"]["ice_enabled"]

    error, data = call_tool("update_task", id: data["id"], ice_enabled: nil)
    assert_not error, data
    assert data["ice_enabled"], "volta a seguir o projeto"
  end

  test "create_task no modo trava recusa outra etapa" do
    error, message = call_tool("create_task", project_id: @project.id, title: "Pulando", stage: 2)
    assert error
    assert_match "strict", message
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

  test "create_many com ref e set_dates pelo MCP" do
    error, data = call_tool("create_many", tasks: [
      { ref: "plano", project_id: @project.id, title: "Plano" },
      { ref: "etapa", parent_ref: "plano", title: "Etapa 1", due_date: "2027-05-01" }
    ])
    assert_not error, data
    plano, etapa = data["tasks"].map { it["id"] }
    assert_equal plano, Card.find(etapa).parent_id
    assert_equal "mcp", Card.find(etapa).activity_logs.first.via

    error, data = call_tool("set_dates", items: [ { id: plano, starts_on: "2027-04-01", due_date: "2027-06-01" }, { id: etapa, starts_on: "2027-04-10" } ])
    assert_not error, data
    assert_equal Date.new(2027, 4, 10), Card.find(etapa).starts_on

    error, data = call_tool("get_task", id: plano)
    assert_not error
    assert_equal [ "2027-04-01", "2027-06-01", [ etapa ] ], [ data["starts_on"], data["due_date"], data["children"].map { it["id"] } ]
  end

  test "set_dates não mexe em card alheio" do
    error, message = call_tool("set_dates", items: [ { id: @secret.id, due_date: "2027-01-01" } ])
    assert error
    assert_match "not found", message
  end

  test "subtarefas em qualquer nível e ideias pelo MCP; ferramentas de passo saíram" do
    names = rpc("tools/list")["result"]["tools"].map { |t| t["name"] }
    assert_empty %w[add_subtask set_subtask_done add_solution use_idea update_solution] - names
    # Um id de passo antigo não pode cair numa subtarefa por engano: as ferramentas de passo saíram.
    assert_empty %w[add_step update_step set_step_done step_to_subtask] & names
    error, sub = call_tool("add_subtask", task_id: @card.id, title: "Tela de login", subtasks: [ "Layout" ])
    assert_not error, sub
    layout = sub["subtasks"].first["id"]
    error, deep = call_tool("add_subtask", parent_id: layout, title: "Cores")
    assert_not error, deep
    error, step = call_tool("add_subtask", task_id: sub["id"], title: "Validar senha")
    assert_not error, step
    error, step = call_tool("set_subtask_done", id: step["id"], done: true)
    assert_not error, step
    error, done = call_tool("set_subtask_done", id: deep["id"], done: true)
    assert_not error, done
    _, task = call_tool("get_task", id: @card.id)
    tree = task["subtasks"].first
    assert_equal [ [ "Layout", false ], [ "Validar senha", true ] ], tree["subtasks"].map { [ it["title"], it["done"] ] }
    assert_equal [ [ "Cores", true ] ], tree["subtasks"].first["subtasks"].map { [ it["title"], it["done"] ] }

    error, idea = call_tool("add_solution", task_id: @card.id, title: "Login social", impact: 8, confidence: 6, ease: 5)
    assert_not error, idea
    error, used = call_tool("use_idea", id: idea["id"])
    assert_not error, used
    assert_equal [ @card.id, idea["id"] ], [ used["parent_id"], used["source_idea"]["id"] ]

    error, message = call_tool("add_subtask", task_id: @secret.id, title: "Intruso")
    assert error
    assert_match "not found", message
    assert @project.activity_intact?
  end
end
