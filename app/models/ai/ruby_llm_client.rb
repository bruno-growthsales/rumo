require "ruby_llm"

# Fala com o provedor pela gem ruby_llm, num contexto próprio (a configuração global da
# gem fica intacta). Devolve Ai::Reply com tokens e o custo que o provedor informar.
class Ai::RubyLlmClient
  TIMEOUT = 60

  # max_tokens limita a resposta (o "Testar conexão" pede quase nada).
  def call(config:, model:, instructions:, messages:, max_tokens: nil)
    chat = context(config).chat(model:, provider: config.provider.to_sym, assume_model_exists: true)
    chat.with_max_output_tokens(max_tokens) if max_tokens
    chat.with_instructions(instructions) if instructions.present?
    *history, last = messages
    history.each { |m| chat.add_message(role: m[:role].to_sym, content: m[:content]) }
    reply = chat.ask(last[:content])
    tokens = reply.tokens
    dollars = (reply.cost.total rescue nil)
    Ai::Reply.new(content: reply.content.to_s, model:, tokens_in: tokens&.input.to_i, tokens_out: tokens&.output.to_i,
                  cost_cents: dollars && dollars * 100)
  end

  # Embedding sempre pelo OpenRouter, com a chave dele (config.embed_key).
  # timeout: segundos (o aviso de repetido espera pouco e não tenta de novo).
  def embed(config:, model:, text:, dimensions:, timeout: nil)
    result = context(config, provider: "openrouter", key: config.embed_key, timeout:)
             .embed(text, model:, provider: :openrouter, assume_model_exists: true, dimensions:)
    dollars = (result.cost.total rescue nil)
    Ai::Embedded.new(vector: result.vector, model: result.model || model, tokens_in: result.tokens&.input.to_i,
                     cost_cents: dollars && dollars * 100)
  end

  private
    def context(config, provider: config.provider, key: config.api_key, timeout: nil)
      RubyLLM.context do |c|
        c.request_timeout = timeout || TIMEOUT
        c.max_retries = timeout ? 0 : 1
        if provider == "openrouter"
          c.openrouter_api_key = key
        else
          c.anthropic_api_key = key
        end
      end
    end
end
