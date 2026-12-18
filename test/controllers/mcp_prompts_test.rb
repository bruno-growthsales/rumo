require "test_helper"

# Prompts do MCP (comandos prontos no cliente) e a origem "ai" dos tokens de agente.
class McpPromptsTest < ActionDispatch::IntegrationTest
  PROMPTS = {
    "break_down_goal" => { "objective_id" => "7" },
    "plan_initiative" => { "card_id" => "12" },
    "weekly_review" => {},
    "whats_missing" => { "objective_id" => "7" }
  }.freeze

  setup do
    @project = build_project(admin: users(:one))
    @card = @project.cards.create!(title: "Pedidos se perdem", area: @project.areas.first)
    _, @token = ApiToken.issue!(users(:one), "Claude")
    _, @agent = ApiToken.issue!(users(:one), "Rotina semanal", agent: true)
    Current.reset
  end

  def rpc(method, params = {}, token: @token)
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method:, params: }.to_json,
                 headers: { "Authorization" => "Bearer #{token}", "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    JSON.parse(response.body)
  end

  def prompt(name, args = {}) = rpc("prompts/get", { name:, arguments: args })

  def prompt_text(name, args = {}) = prompt(name, args).dig("result", "messages", 0, "content", "text")

  test "lista os prompts com seus argumentos" do
    prompts = rpc("prompts/list")["result"]["prompts"].index_by { it["name"] }
    assert_equal PROMPTS.keys.sort, prompts.keys.sort
    assert_equal [ [ "card_id", true ], [ "starts_on", false ] ], prompts["plan_initiative"]["arguments"].map { [ it["name"], it["required"] ] }
    assert prompts.values.all? { it["description"].present? }
  end

  test "cada prompt devolve instruções que usam as ferramentas" do
    PROMPTS.each do |name, args|
      text = prompt_text(name, args)
      assert text.present?, name
      tools = text.scan(/\b[a-z]+(?:_[a-z]+)+\b/).uniq & RumoMcp::TOOLS.map(&:name_value)
      assert tools.any?, name
    end
  end

  test "break_down_goal propõe tudo num lote e fecha com aceitar ou desfazer" do
    text = prompt_text("break_down_goal", "goal" => "1.000 clientes pagantes até dez/2027", "project_id" => @project.id.to_s)
    batch = text[/batch_id "(goal-[\w-]+)"/, 1]
    assert batch
    assert_match "proposed: true", text
    %w[create_objective create_metric link_initiative create_many accept_proposed undo_batch].each { assert_match it, text }
    assert_match "1.000 clientes pagantes", text
    assert_match "project_id #{@project.id}", text
    assert_match "objective #7", prompt_text("break_down_goal", "objective_id" => "7")
  end

  test "plan_initiative usa subtarefas, dependências, datas e lock_mode" do
    text = prompt_text("plan_initiative", "card_id" => @card.id.to_s, "starts_on" => "2027-01-04")
    %w[create_many link_tasks set_dates lock_mode 2027-01-04].each { assert_match it, text }
    assert_match "parent_id #{@card.id}", text
  end

  test "weekly_review pede confirmação, e numa rotina não posta comentário" do
    text = prompt_text("weekly_review", "project_id" => @project.id.to_s)
    %w[get_objective analyze team_status get_time_report add_comment].each { assert_match it, text }
    assert_match "post only the ones the person confirms", text
    assert_match "all of my projects", prompt_text("weekly_review", "project_id" => "all")
    assert_match "do not post any comment", prompt_text("weekly_review", "mode" => "unattended")
  end

  test "whats_missing lê o painel e as alavancas sem iniciativa" do
    text = prompt_text("whats_missing", "objective_id" => "7")
    assert_match "get_objective id 7", text
    assert_match "levers without initiatives", text
  end

  test "argumentos inválidos voltam como erro de parâmetro" do
    {
      [ "plan_initiative", {} ] => "card_id",
      [ "plan_initiative", { "card_id" => "abc" } ] => "card_id",
      [ "plan_initiative", { "card_id" => "3", "starts_on" => "2027-02-30" } ] => "starts_on",
      [ "break_down_goal", {} ] => "objective_id or goal",
      [ "break_down_goal", { "goal" => "x" * 501 } ] => "goal",
      [ "weekly_review", { "project_id" => "-1" } ] => "project_id",
      [ "weekly_review", { "mode" => "sempre" } ] => "mode",
      [ "whats_missing", { "objective_id" => "7", "extra" => "1" } ] => "unknown",
      [ "nao_existe", {} ] => "not found"
    }.each do |(name, args), message|
      error = prompt(name, args)["error"]
      assert_equal -32602, error&.dig("code"), "#{name} #{args}"
      assert_match message, error["message"]
    end
  end

  test "token de agente grava a origem ai; o comum continua mcp" do
    result = rpc("tools/call", { name: "update_task", arguments: { id: @card.id, title: "Pedidos somem" } }, token: @agent)["result"]
    assert_not result["isError"], result
    assert_equal "ai", @card.activity_logs.order(:seq).last.via
    rpc("tools/call", { name: "update_task", arguments: { id: @card.id, title: "Pedidos sumem" } })
    assert_equal "mcp", @card.activity_logs.order(:seq).last.via
    assert @project.activity_intact?
  end

  test "leitura de métrica pela API com token de agente também é ai" do
    users(:one).update!(strategist: true)
    metric = Objective.create!(title: "Clientes").metrics.create!(name: "Clientes pagantes", target_value: 1000)
    post "/api/metrics/#{metric.id}/readings", params: { value: 12 }.to_json, headers: { "Authorization" => "Bearer #{@agent}", "Content-Type" => "application/json" }
    assert_response :created
    assert_equal "ai", metric.readings.sole.via
  end

  test "cria token de agente pela tela de configurações" do
    sign_in_as users(:one)
    post api_tokens_path, params: { name: "Rotina", agent: "1" }
    assert ApiToken.find_by!(name: "Rotina").agent?
    post api_tokens_path, params: { name: "Notebook" }
    assert_not ApiToken.find_by!(name: "Notebook").agent?
  end
end
