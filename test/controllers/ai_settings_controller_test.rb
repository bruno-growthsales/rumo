require "test_helper"

# IA do projeto em Configurações › Projeto e a prévia da importação.
class AiSettingsControllerTest < ActionDispatch::IntegrationTest
  MESSY = "Dor do cliente;Sugestão;Nota\nPedidos se perdem;Canal único;9\n"

  setup do
    @project = build_project(admin: users(:one), leitor: users(:two))
  end

  def csv(text) = Rack::Test::UploadedFile.new(StringIO.new(text), "text/csv", original_filename: "ice.csv")

  test "sem chave na instância a tela não mostra IA" do
    sign_in_as users(:one)
    get settings_path(@project, tab: "projeto")
    assert_nil inertia_props["ai"]
    assert_equal false, inertia_props["permission"]["aiEnabled"]
  end

  test "admin vê consumo e limite; leitor não" do
    enable_ai!
    @project.update!(ai_enabled: true, ai_monthly_limit_cents: 1000)
    @project.ai_usages.create!(user: users(:one), task: "import_mapping", model: "x", cost_cents: 12.5)
    sign_in_as users(:one)
    get settings_path(@project, tab: "projeto")
    assert_equal({ "enabled" => true, "limitUsd" => 10.0, "limitCents" => 1000, "spentCents" => 12.5, "calls" => 1, "exceeded" => false }, inertia_props["ai"])
    assert inertia_props["permission"]["aiEnabled"]

    sign_in_as users(:two)
    get settings_path(@project, tab: "perfil")
    assert_nil inertia_props["ai"]
    assert_equal false, inertia_props["permission"]["aiEnabled"]
  end

  test "só admin liga a IA e muda o limite" do
    enable_ai!
    sign_in_as users(:two)
    patch project_path(@project), params: { ai_enabled: "1", ai_monthly_limit_usd: "5" }, headers: { "X-Rumo-Via" => "settings" }
    assert_not @project.reload.ai_enabled?

    sign_in_as users(:one)
    patch project_path(@project), params: { ai_enabled: "1", ai_monthly_limit_usd: "5,25" }, headers: { "X-Rumo-Via" => "settings" }
    assert_equal [ true, 525 ], @project.reload.then { [ it.ai_enabled?, it.ai_monthly_limit_cents ] }
    assert_equal "settings", @project.activity_logs.find_by!(what: "project.ai_enabled").via
  end

  test "prévia em JSON com o mapeamento da IA, sem gravar cards" do
    enable_ai!("{\"problem\": \"Dor do cliente\", \"idea\": \"Sugestão\", \"impact\": \"Nota\"}")
    @project.update!(ai_enabled: true)
    sign_in_as users(:one)
    assert_no_difference -> { @project.cards.count } do
      post preview_project_import_path(@project), params: { file: csv(MESSY) }, as: :multipart_form
    end
    assert_response :success
    body = response.parsed_body
    assert_equal [ "ai", { "problem" => "Dor do cliente", "idea" => "Sugestão", "impact" => "Nota" } ], body.values_at("source", "mapping")
    assert_equal 1, @project.ai_usages.count
  end

  test "leitor não pede prévia nem importa" do
    enable_ai!
    @project.update!(ai_enabled: true)
    sign_in_as users(:two)
    post preview_project_import_path(@project), params: { file: csv(MESSY) }
    assert_not_equal 200, response.status
    assert_empty Ai.client.calls
  end

  test "importa com o mapeamento confirmado" do
    sign_in_as users(:one)
    mapping = { problem: "Dor do cliente", idea: "Sugestão", impact: "Nota" }
    post project_import_path(@project), params: { file: csv(MESSY), mapping: }
    assert_redirected_to project_path(@project)
    assert_equal 9, @project.cards.find_by!(title: "Pedidos se perdem").solutions.sole.impact
  end

  test "CSV inválido na prévia" do
    sign_in_as users(:one)
    post preview_project_import_path(@project), params: { file: csv("a,\"b\n1,2") }
    assert_response :unprocessable_entity
  end
end
