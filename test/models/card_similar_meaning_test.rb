require "test_helper"

# Aviso de repetido pelo sentido: junta o título (trigramas) com os vetores (embeddings).
class CardSimilarMeaningTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    as users(:one)
    enable_embeddings!
    @project = build_project(admin: users(:one))
    @project.update!(ai_enabled: true)
    perform_enqueued_jobs do
      @lost = card("Pedidos somem no WhatsApp")
      @hire = card("Contratar designer para o site")
    end
  end

  def card(title) = @project.cards.create!(title:, area: @project.areas.first)
  def found(text, **opts) = Card.find_similar(@project, text, **opts).map { [ _1.card.title, _1.source ] }
  def query_calls = Ai.client.calls.count { _1[:timeout] == Card::SIMILAR_QUERY_TIMEOUT }

  test "acha o mesmo problema escrito com outras palavras, que o título não pega" do
    assert_empty Card.similar_to(@project, "Perdemos encomendas no WhatsApp")
    assert_equal [ [ "Pedidos somem no WhatsApp", "meaning" ] ], found("Perdemos encomendas no WhatsApp")
    match = Card.find_similar(@project, "Perdemos encomendas no WhatsApp").sole
    assert_operator match.similarity, :>=, Card::SIMILAR_MEANING_MIN
  end

  test "texto sem relação não aparece" do
    assert_empty found("Nota fiscal sai com valor errado")
  end

  test "o título continua valendo e fica com a maior nota" do
    match = Card.find_similar(@project, "Pedidos somem no WhatsApp").find { _1.card == @lost }
    assert_in_delta 1.0, match.similarity, 0.001
    assert_equal 1, Card.find_similar(@project, "Pedidos somem no WhatsApp").count { _1.card == @lost }
  end

  test "sem IA no projeto é só o título, igual a antes" do
    @project.update!(ai_enabled: false)
    assert_empty found("Perdemos encomendas no WhatsApp")
    assert_equal [ [ "Pedidos somem no WhatsApp", "title" ] ], found("Pedidos somem no whatsapp hoje")
    assert_equal 0, query_calls
  end

  test "o mesmo texto não chama o provedor de novo enquanto está guardado" do
    with_cache do
      2.times { found("Perdemos encomendas no WhatsApp") }
      assert_equal 1, query_calls
      found("Perdemos encomendas no Instagram")
      assert_equal 2, query_calls
    end
  end

  test "provedor falhando ou lento cai no título, sem erro" do
    Ai.client.embed_error = Faraday::TimeoutError.new("timeout")
    assert_empty found("Perdemos encomendas no WhatsApp")
    assert_equal [ [ "Pedidos somem no WhatsApp", "title" ] ], found("Pedidos somem no whatsapp hoje")
  end

  test "limite do mês cai no título, sem chamar o provedor" do
    @project.update!(ai_monthly_limit_cents: 0)
    assert_empty found("Perdemos encomendas no WhatsApp")
    assert_equal 0, query_calls
  end

  test "registra o consumo como similar_query, com espera curta" do
    found("Perdemos encomendas no WhatsApp")
    usage = @project.ai_usages.where(task: "similar_query").sole
    assert_equal Ai::DEFAULT_EMBED_MODEL, usage.model
    assert_equal Card::SIMILAR_QUERY_TIMEOUT, Ai.client.calls.last[:timeout]
  end

  test "except, cancelado e outro projeto ficam de fora também pelo sentido" do
    assert_empty found("Perdemos encomendas no WhatsApp", except: @lost.id)
    @lost.update_columns(stage: Card.stages[:canceled])
    assert_empty found("Perdemos encomendas no WhatsApp")
  end

  private
    def with_cache
      original = Rails.cache
      Rails.cache = ActiveSupport::Cache::MemoryStore.new
      yield
    ensure
      Rails.cache = original
    end
end
