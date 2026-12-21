require "test_helper"

class AiSettingTest < ActiveSupport::TestCase
  KEY = "sk-ant-segredo-0123456789".freeze
  ROUTER_KEY = "sk-or-segredo-9876543210".freeze

  def save!(by: users(:one), **attrs) = AiSetting.instance.tap { it.change({ provider: "anthropic", anthropic_api_key: KEY }.merge(attrs), by:) }

  test "chaves ficam criptografadas no banco e voltam legíveis só pelo modelo" do
    save!(openrouter_api_key: ROUTER_KEY)
    raw = AiSetting.connection.select_one("SELECT anthropic_api_key, openrouter_api_key FROM ai_settings WHERE id = 1")
    raw.each_value do |value|
      assert value.present?
      assert_not_includes value, KEY
      assert_not_includes value, ROUTER_KEY
    end
    assert_equal [ KEY, ROUTER_KEY ], AiSetting.current.then { [ it.anthropic_api_key, it.openrouter_api_key ] }
    # Nem o inspect (logs, console, erros) mostra a chave.
    assert_not_includes AiSetting.current.inspect, KEY
  end

  test "valida o provedor e uma linha só" do
    s = AiSetting.instance
    s.provider = "outro"
    assert_not s.valid?
    assert_equal [ :provider ], s.errors.attribute_names
    save!
    assert_raises(ActiveRecord::StatementInvalid) { AiSetting.create!(id: 2, provider: "anthropic") }
    assert_equal 1, AiSetting.count
  end

  test "interface vence o ambiente, campo a campo; sem interface, vale o ambiente" do
    env = { "AI_PROVIDER" => "openrouter", "OPENROUTER_API_KEY" => "do-ambiente", "ANTHROPIC_API_KEY" => "anthropic-do-ambiente", "AI_MODEL_SMART" => "modelo-do-ambiente" }
    assert_equal [ "openrouter", "do-ambiente" ], Ai::Config.effective(env).then { [ it.provider, it.api_key ] }
    assert_equal "env", AiSetting.source(env)

    save!(model_fast: "claude-x")
    config = Ai::Config.effective(env)
    assert_equal [ "anthropic", KEY, "claude-x", "modelo-do-ambiente" ], [ config.provider, config.api_key, config.fast, config.smart ]
    assert_equal "interface", AiSetting.source(env)
    assert_equal({ "anthropic" => "interface", "openrouter" => "env" }, AiSetting.key_sources(env))

    # Provedor escolhido na tela, chave só no ambiente: usa a do ambiente.
    AiSetting.current.change({ provider: "openrouter" }, by: users(:one))
    assert_equal [ "openrouter", "do-ambiente", "claude-x" ], Ai::Config.effective(env).then { [ it.provider, it.api_key, it.fast ] }

    AiSetting.current.destroy!
    assert_equal "openrouter", Ai::Config.effective(env).provider
    assert_equal "none", AiSetting.source({})
  end

  test "Ai lê a configuração salva a cada chamada, sem reiniciar" do
    Ai.config = nil
    save!(provider: "openrouter", openrouter_api_key: ROUTER_KEY)
    assert Ai.available?
    assert_equal [ "openrouter", ROUTER_KEY, "anthropic/claude-haiku-5.5" ], Ai.config.then { [ it.provider, it.api_key, it.fast ] }
    AiSetting.current.change({ provider: "anthropic" }, by: users(:one))
    assert_equal [ "anthropic", KEY ], Ai.config.then { [ it.provider, it.api_key ] }
  end

  test "chave em branco mantém a salva; remove_key! apaga só aquela" do
    save!(openrouter_api_key: ROUTER_KEY)
    s = AiSetting.current
    s.change({ provider: "anthropic", anthropic_api_key: "", openrouter_api_key: "  ", model_fast: "x" }, by: users(:two))
    s.reload
    assert_equal [ KEY, ROUTER_KEY, "x", users(:two) ], [ s.anthropic_api_key, s.openrouter_api_key, s.model_fast, s.updated_by ]

    s.change({ anthropic_api_key: " nova-chave " }, by: users(:one))
    assert_equal "nova-chave", s.reload.anthropic_api_key

    s.remove_key!("anthropic", by: users(:two))
    s.reload
    assert_equal [ nil, ROUTER_KEY, users(:two) ], [ s.anthropic_api_key, s.openrouter_api_key, s.updated_by ]
  end

  test "to_h diz só se a chave existe, nunca o valor" do
    save!
    h = AiSetting.current.to_h
    assert_equal({ "anthropic" => true, "openrouter" => false }, h[:keysSet])
    assert_not_includes h.to_json, KEY
  end

  test "Testar conexão faz uma chamada mínima e devolve o erro sem a chave" do
    Ai.config = nil
    save!
    assert_nil Ai.ping
    call = Ai.client.calls.last
    assert_equal [ KEY, "claude-haiku-5-5", 5 ], [ call[:config].api_key, call[:model], call[:max_tokens] ]

    Ai.client = FakeAiClient.new(RuntimeError.new("401 invalid x-api-key #{KEY}"))
    error = Ai.ping
    assert_match "RuntimeError: 401 invalid x-api-key [FILTERED]", error
    assert_no_match KEY, error

    AiSetting.current.remove_key!("anthropic", by: users(:one))
    assert_raises(Ai::Unavailable) { Ai.ping } unless ENV["ANTHROPIC_API_KEY"].present?
  end

  test "chave que não decifra (SECRET_KEY_BASE trocado) conta como ausente" do
    save!
    AiSetting.connection.execute("UPDATE ai_settings SET anthropic_api_key = '{\"p\":\"lixo\",\"h\":{}}' WHERE id = 1")
    s = AiSetting.current
    assert_nil s.key_for("anthropic")
    assert_not Ai::Config.from_setting(s, {}).available?
    assert_equal false, s.to_h[:keysSet]["anthropic"]
  end
end
