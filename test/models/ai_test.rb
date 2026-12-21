require "test_helper"

class AiTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project(admin: users(:one), leitor: users(:two))
  end

  test "config lê o ambiente e fica desligada sem chave" do
    assert_not Ai::Config.from_env({}).available?
    config = Ai::Config.from_env("ANTHROPIC_API_KEY" => "k")
    assert config.available?
    assert_equal [ "anthropic", "claude-haiku-5-5", "claude-opus-5-5" ], [ config.provider, config.fast, config.smart ]
    router = Ai::Config.from_env("AI_PROVIDER" => "openrouter", "OPENROUTER_API_KEY" => "k", "AI_MODEL_FAST" => "google/gemini-x")
    assert_equal [ "openrouter", "google/gemini-x", "anthropic/claude-opus-5.5" ], [ router.provider, router.fast, router.smart ]
    assert_not Ai::Config.from_env("AI_PROVIDER" => "openrouter", "ANTHROPIC_API_KEY" => "k").available?
    assert_not Ai::Config.from_env("AI_PROVIDER" => "outro", "ANTHROPIC_API_KEY" => "k").available?
  end

  test "sem chave na instância ninguém usa IA" do
    @project.update!(ai_enabled: true)
    assert_not Permission.new(users(:one), @project).can_use_ai?
    assert_raises(Ai::Unavailable) { Ai.chat(task: :import_mapping, project: @project, user: users(:one), prompt: "oi") }
  end

  test "projeto desligado nunca chama a IA" do
    enable_ai!("resposta")
    assert_not Permission.new(users(:one), @project).can_use_ai?
    assert_raises(Ai::Unavailable) { Ai.chat(task: :import_mapping, project: @project, user: users(:one), prompt: "oi") }
    assert_empty Ai.client.calls
    assert_equal 0, AiUsage.count
  end

  test "leitor nunca usa IA, mesmo com o projeto ligado" do
    enable_ai!("resposta")
    @project.update!(ai_enabled: true)
    assert Permission.new(users(:one), @project).to_h[:aiEnabled]
    assert_not Permission.new(users(:two), @project).to_h[:aiEnabled]
    assert_raises(Ai::Unavailable) { Ai.chat(task: :import_mapping, project: @project, user: users(:two), prompt: "oi") }
    assert_empty Ai.client.calls
  end

  test "chat escolhe o modelo da tarefa, pede o idioma da pessoa e registra o uso" do
    enable_ai!("resposta")
    @project.update!(ai_enabled: true)
    users(:one).update!(locale: "es")
    reply = Ai.chat(task: :import_mapping, project: @project, user: users(:one), prompt: "oi", system: "Seja breve.")
    assert_equal "resposta", reply.content
    call = Ai.client.calls.last
    assert_equal "claude-haiku-5-5", call[:model]
    assert_includes call[:instructions], "Seja breve."
    assert_includes call[:instructions], "Spanish"
    assert_equal [ { role: "user", content: "oi" } ], call[:messages]
    usage = @project.ai_usages.last
    assert_equal [ "import_mapping", "claude-haiku-5-5", 1_000, 200, users(:one) ], [ usage.task, usage.model, usage.tokens_in, usage.tokens_out, usage.user ]
    # 1000 × 10 + 200 × 50 centavos por milhão de tokens.
    assert_equal BigDecimal("0.02"), usage.cost_cents
  end

  test "falha do provedor vira Ai::Failed e não registra uso" do
    enable_ai!(RuntimeError.new("timeout"))
    @project.update!(ai_enabled: true)
    assert_raises(Ai::Failed) { Ai.chat(task: :import_mapping, project: @project, user: users(:one), prompt: "oi") }
    assert_equal 0, AiUsage.count
  end

  test "limite do mês bloqueia antes de chamar" do
    enable_ai!("resposta")
    @project.update!(ai_enabled: true, ai_monthly_limit_cents: 5)
    @project.ai_usages.create!(user: users(:one), task: "import_mapping", model: "x", cost_cents: 3, created_at: 1.month.ago)
    @project.ai_usages.create!(user: users(:one), task: "import_mapping", model: "x", cost_cents: 4)
    assert_not Ai::Budget.new(@project).exceeded?
    Ai.chat(task: :import_mapping, project: @project, user: users(:one), prompt: "oi")
    @project.ai_usages.create!(user: users(:one), task: "import_mapping", model: "x", cost_cents: 1)
    assert Ai::Budget.new(@project).exceeded?
    assert_raises(Ai::OverBudget) { Ai.chat(task: :import_mapping, project: @project, user: users(:one), prompt: "oi") }
    assert_equal 1, Ai.client.calls.size
    @project.update!(ai_monthly_limit_cents: nil)
    assert_not Ai::Budget.new(@project).exceeded?
  end

  test "preço: ambiente vale mais que a tabela; sem preço usa o custo informado" do
    assert_equal BigDecimal("0.02"), Ai::Pricing.cost_cents("claude-haiku-5-5", 1_000, 200, env: {})
    assert_equal BigDecimal("3"), Ai::Pricing.cost_cents("claude-haiku-5-5", 1_000_000, 0, env: { "AI_PRICES" => "claude-haiku-5-5=3:9; ruim" })
    assert_equal BigDecimal("1.5"), Ai::Pricing.cost_cents("outro/modelo", 10, 10, reported: 1.5, env: {})
    assert_equal 0, Ai::Pricing.cost_cents("outro/modelo", 10, 10, env: {})
  end

  test "limite mensal na tela em dólares" do
    @project.update!(ai_monthly_limit_usd: "12,50")
    assert_equal 1250, @project.ai_monthly_limit_cents
    assert_equal 12.5, @project.ai_monthly_limit_usd
    @project.update!(ai_monthly_limit_usd: "")
    assert_nil @project.ai_monthly_limit_cents
    assert_not @project.update(ai_monthly_limit_usd: "muito")
  end

  test "ligar a IA vai para o histórico" do
    @project.update!(ai_enabled: true)
    log = @project.activity_logs.find_by!(what: "project.ai_enabled")
    assert_equal [ "false", "true" ], [ log.from_value, log.to_value ]
    assert @project.activity_intact?
  end
end
