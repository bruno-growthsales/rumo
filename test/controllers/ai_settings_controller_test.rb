require "test_helper"

# IA da instância em Configurações › Sistema: só admin do sistema, e a chave nunca volta.
class AiSettingsControllerTest < ActionDispatch::IntegrationTest
  KEY = "sk-ant-segredo-0123456789".freeze
  ROUTER_KEY = "sk-or-segredo-9876543210".freeze
  PARAMS = { provider: "anthropic", anthropic_api_key: KEY, openrouter_api_key: ROUTER_KEY, model_fast: "", model_smart: "claude-opus-x" }.freeze

  setup do
    Ai.config = nil
    @project = build_project(admin: users(:one))
    users(:two).update!(system_admin: true)
    @project.memberships.create!(user: users(:two), role: "leitor", accepted_at: Time.current)
  end

  def secrets_absent!
    [ KEY, ROUTER_KEY ].each { |key| assert_not_includes response.body, key }
    [ KEY, ROUTER_KEY ].each { |key| assert_not_includes flash.to_h.to_s, key }
  end

  test "quem não é admin do sistema não salva, não remove e não testa, mesmo sendo admin do projeto" do
    sign_in_as users(:one)
    patch ai_setting_path, params: PARAMS
    assert_equal I18n.t("flash.denied", locale: :"pt-BR"), flash[:alert]
    assert_nil AiSetting.current

    AiSetting.instance.change(PARAMS, by: users(:two))
    delete key_ai_setting_path, params: { provider: "anthropic" }
    assert_equal KEY, AiSetting.current.anthropic_api_key
    delete ai_setting_path
    assert AiSetting.current

    post test_ai_setting_path
    assert_equal I18n.t("flash.denied", locale: :"pt-BR"), flash[:alert]
    assert_empty Ai.client.calls
  end

  test "admin do sistema salva; chave em branco mantém a salva; a resposta nunca traz a chave" do
    sign_in_as users(:two)
    patch ai_setting_path, params: PARAMS, headers: { "X-Rumo-Via" => "settings" }
    s = AiSetting.current
    assert_equal [ "anthropic", KEY, ROUTER_KEY, nil, "claude-opus-x", users(:two) ], [ s.provider, s.anthropic_api_key, s.openrouter_api_key, s.model_fast, s.model_smart, s.updated_by ]
    assert_equal I18n.t("flash.ai_saved", locale: :"pt-BR"), flash[:notice]
    secrets_absent!

    patch ai_setting_path, params: PARAMS.merge(provider: "openrouter", anthropic_api_key: "", openrouter_api_key: "")
    s.reload
    assert_equal [ "openrouter", KEY, ROUTER_KEY ], [ s.provider, s.anthropic_api_key, s.openrouter_api_key ]
    secrets_absent!
  end

  test "erro de validação volta sem a chave digitada" do
    sign_in_as users(:two)
    patch ai_setting_path, params: PARAMS.merge(provider: "outro", anthropic_api_key: "x" * 1_001)
    assert_nil AiSetting.current
    errors = session[:inertia_errors].with_indifferent_access
    assert_equal [ "Provedor não está incluído na lista", "Chave da Anthropic é muito longo (máximo: 1000 caracteres)" ], errors.values_at(:provider, :anthropic_api_key)
    assert_not_includes errors.to_s, "x" * 1_001
  end

  test "aba Sistema mostra de onde vem cada chave, nunca o valor" do
    AiSetting.instance.change(PARAMS, by: users(:two))

    sign_in_as users(:one)
    get settings_path(@project, tab: "sistema")
    assert_not inertia_props.key?("aiSystem")
    secrets_absent!

    sign_out
    sign_in_as users(:two)
    get settings_path(@project, tab: "sistema")
    ai = inertia_props["aiSystem"]
    assert_equal [ "interface", true ], ai.values_at("source", "available")
    assert_equal({ "anthropic" => "interface", "openrouter" => "interface" }, ai["keys"])
    assert_equal({ "anthropic" => true, "openrouter" => true }, ai.dig("setting", "keysSet"))
    assert_equal [ "anthropic", nil, "claude-opus-x", users(:two).name ], ai["setting"].values_at("provider", "modelFast", "modelSmart", "updatedBy")
    assert_equal "claude-haiku-5-5", ai.dig("defaults", "anthropic", "fast") unless ENV["AI_MODEL_FAST"].present?
    secrets_absent!
  end

  test "remover chave apaga só a do provedor; remover tudo volta para o ambiente" do
    AiSetting.instance.change(PARAMS, by: users(:one))
    sign_in_as users(:two)
    delete key_ai_setting_path, params: { provider: "anthropic" }
    s = AiSetting.current
    assert_equal [ nil, ROUTER_KEY, users(:two) ], [ s.anthropic_api_key, s.openrouter_api_key, s.updated_by ]
    assert_equal I18n.t("flash.ai_key_removed", locale: :"pt-BR"), flash[:notice]

    delete key_ai_setting_path, params: { provider: "outro" }
    assert_equal I18n.t("flash.denied", locale: :"pt-BR"), flash[:alert]

    delete ai_setting_path
    assert_nil AiSetting.current
  end

  test "testar conexão usa a chave salva e mostra o erro sem ela" do
    AiSetting.instance.change(PARAMS, by: users(:one))
    sign_in_as users(:two)
    post test_ai_setting_path
    assert_equal I18n.t("flash.ai_test_ok", locale: :"pt-BR"), flash[:notice]
    assert_equal KEY, Ai.client.calls.last[:config].api_key

    Ai.client = FakeAiClient.new(RuntimeError.new("401 invalid x-api-key: #{KEY}"))
    post test_ai_setting_path
    assert_match "O provedor de IA não respondeu", flash[:alert]
    assert_match "[FILTERED]", flash[:alert]
    secrets_absent!
  end

  test "testar conexão sem configuração avisa e não chama o provedor" do
    Ai.config = Ai::Config.new
    sign_in_as users(:two)
    post test_ai_setting_path
    assert_equal I18n.t("flash.ai_test_unavailable", locale: :"pt-BR"), flash[:alert]
    assert_empty Ai.client.calls
  end
end
