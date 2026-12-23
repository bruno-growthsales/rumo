require "test_helper"
require "ruby_llm/test_helper"

# O cliente de verdade, com as respostas simuladas pela própria gem (sem rede nem chave).
class AiRubyLlmClientTest < ActiveSupport::TestCase
  include RubyLLM::TestHelper

  test "fala com o provedor configurado e devolve texto, tokens e custo informado" do
    stub_replies "{\"problem\": \"Dor\"}", cost: 0.002
    config = Ai::Config.new(provider: "openrouter", api_key: "k", fast: "anthropic/claude-haiku-5.5", smart: "anthropic/claude-opus-5.5")
    reply = Ai::RubyLlmClient.new.call(config:, model: config.fast, instructions: "JSON only.", messages: [ { role: "user", content: "oi" } ])
    assert_equal "{\"problem\": \"Dor\"}", reply.content
    assert_equal "anthropic/claude-haiku-5.5", reply.model
    assert_equal [ 1, 1 ], [ reply.tokens_in, reply.tokens_out ]
    assert_in_delta 0.2, reply.cost_cents, 0.0001
  end

  test "embedding vai pelo OpenRouter com a chave dele, mesmo com o provedor anthropic" do
    config = Ai::Config.new(provider: "anthropic", api_key: "chave-anthropic", embed_key: "chave-openrouter", embed_model: Ai::DEFAULT_EMBED_MODEL)
    seen = nil
    fake = lambda do |text, **opts|
      seen = opts.merge(text:, key: opts[:context].config.openrouter_api_key)
      RubyLLM::Embedding.new(vectors: [ 0.1 ] * 3072, model: opts[:model], input_tokens: 12)
    end
    original = RubyLLM::Embedding.method(:embed)
    RubyLLM::Embedding.define_singleton_method(:embed, &fake)
    begin
      result = Ai::RubyLlmClient.new.embed(config:, model: config.embed_model, text: "Pedidos se perdem", dimensions: 1536)
    ensure
      RubyLLM::Embedding.define_singleton_method(:embed, original)
    end
    assert_equal [ "Pedidos se perdem", :openrouter, Ai::DEFAULT_EMBED_MODEL, 1536, "chave-openrouter" ],
                 seen.values_at(:text, :provider, :model, :dimensions, :key)
    assert_equal [ 3072, Ai::DEFAULT_EMBED_MODEL, 12 ], [ result.vector.size, result.model, result.tokens_in ]
  end

  test "aceita limite de tokens na resposta (Testar conexão)" do
    stub_replies "ok"
    config = Ai::Config.new(provider: "anthropic", api_key: "k", fast: "claude-haiku-5-5", smart: "claude-opus-5-5")
    reply = Ai::RubyLlmClient.new.call(config:, model: config.fast, instructions: nil, messages: [ { role: "user", content: "ping" } ], max_tokens: 5)
    assert_equal "ok", reply.content
  end
end
