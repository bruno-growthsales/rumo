require "test_helper"

class CardEmbeddingTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    as users(:one)
    enable_embeddings!
    @project = build_project(admin: users(:one))
    @project.update!(ai_enabled: true)
    clear_enqueued_jobs
  end

  def new_card(title = "Pedidos se perdem no WhatsApp", **attrs) = @project.cards.create!(title:, creator: users(:one), **attrs)
  def embed_calls = Ai.client.calls.count { _1.key?(:dimensions) }

  test "card novo ganha o vetor; editar o título recalcula uma vez e outro campo não" do
    card = perform_enqueued_jobs { new_card }
    assert_equal 1, embed_calls
    assert_equal [ Ai::DEFAULT_EMBED_MODEL, Ai::EMBEDDING_DIMENSIONS ], [ card.card_embedding.model, card.card_embedding.embedding.size ]

    perform_enqueued_jobs { card.update!(title: "Pedidos se perdem no e-mail") }
    assert_equal 2, embed_calls

    assert_no_enqueued_jobs(only: CardEmbeddingJob) { card.update!(kpi: "Pedidos perdidos por semana") }
    # O mesmo texto não chama o provedor de novo.
    CardEmbedding.refresh!(card.reload)
    assert_equal 2, embed_calls
  end

  test "impacto, aprendizado e ideias entram no texto e recalculam" do
    card = perform_enqueued_jobs { new_card(impact: "Nenhum pedido perdido") }
    assert_includes card.embedding_text, "Nenhum pedido perdido"

    idea = perform_enqueued_jobs { card.solutions.create!(title: "Canal único de pedidos") }
    assert_equal 2, embed_calls
    assert_includes card.reload.embedding_text, "Canal único de pedidos"

    perform_enqueued_jobs { idea.discard! }
    assert_equal 3, embed_calls
    assert_not_includes card.reload.embedding_text, "Canal único de pedidos"

    perform_enqueued_jobs { card.update!(learned: "Centralizar resolveu") }
    assert_equal 4, embed_calls
  end

  test "projeto sem IA não gera vetor" do
    @project.update!(ai_enabled: false)
    assert_no_enqueued_jobs(only: CardEmbeddingJob) { new_card }
    assert_nil CardEmbedding.refresh!(@project.cards.last)
    assert_equal 0, embed_calls
    assert_equal 0, CardEmbedding.count
  end

  test "sem a chave do OpenRouter não gera vetor, mesmo com a IA de chat ligada" do
    enable_ai!("{}")
    assert Ai.available?
    assert_no_enqueued_jobs(only: CardEmbeddingJob) { new_card }
    assert_equal 0, CardEmbedding.count
  end

  test "ligar a IA no projeto gera o vetor dos cards que já existiam" do
    @project.update!(ai_enabled: false)
    cards = [ new_card, new_card("Atraso na entrega") ]
    perform_enqueued_jobs { @project.update!(ai_enabled: true) }
    assert_equal cards.map(&:id).sort, CardEmbedding.pluck(:card_id).sort
  end

  test "Ai.embed corta no tamanho guardado, normaliza e registra o consumo" do
    vector = Ai.embed("Pedidos se perdem", project: @project)
    assert_equal Ai::EMBEDDING_DIMENSIONS, vector.size
    assert_in_delta 1.0, Math.sqrt(vector.sum { _1 * _1 }), 1e-9
    assert_equal Ai::EMBEDDING_DIMENSIONS, Ai.client.calls.last[:dimensions]

    usage = @project.ai_usages.sole
    assert_equal [ "card_embedding", Ai::DEFAULT_EMBED_MODEL, nil ], [ usage.task, usage.model, usage.user_id ]
    assert_equal Ai::Pricing.cost_cents(Ai::DEFAULT_EMBED_MODEL, usage.tokens_in, 0), usage.cost_cents
  end

  test "vetor menor que o guardado é erro do provedor" do
    assert_raises(Ai::Failed) { Ai.fit([ 1.0 ] * 10) }
    assert_raises(Ai::Failed) { Ai.fit([ 0.0 ] * Ai::EMBEDDING_DIMENSIONS) }
  end

  test "no limite do mês o job desiste sem gravar" do
    @project.update!(ai_monthly_limit_cents: 0)
    perform_enqueued_jobs { new_card }
    assert_equal 0, embed_calls
    assert_equal 0, CardEmbedding.count
  end

  test "cards parecidos pelo sentido, só do mesmo projeto" do
    perform_enqueued_jobs do
      @base = new_card("Pedidos se perdem no WhatsApp")
      @close = new_card("Pedidos do WhatsApp se perdem à noite")
      @far = new_card("Contratar designer para o site")
    end
    other = build_project(admin: users(:one))
    perform_enqueued_jobs do
      other.update!(ai_enabled: true)
      other.cards.create!(title: "Pedidos se perdem no WhatsApp", creator: users(:one))
    end

    assert_equal [ @close, @far ], @base.similar_by_meaning.to_a
    assert_empty Card.new(project: @project).similar_by_meaning
  end

  test "a chave do OpenRouter serve aos embeddings mesmo com o provedor anthropic" do
    config = Ai::Config.from_env("ANTHROPIC_API_KEY" => "a", "OPENROUTER_API_KEY" => "o", "AI_MODEL_EMBED" => "qwen/qwen3-embedding-8b")
    assert_equal [ "anthropic", "o", "qwen/qwen3-embedding-8b" ], [ config.provider, config.embed_key, config.embed_model ]
    assert config.embeddings_available?
    assert_not Ai::Config.from_env("ANTHROPIC_API_KEY" => "a").embeddings_available?
    assert_equal Ai::DEFAULT_EMBED_MODEL, Ai::Config.from_env("OPENROUTER_API_KEY" => "o").embed_model
  end
end
