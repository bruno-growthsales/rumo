# Base de IA do Rumo, desligada por padrão. Provedor e modelos vêm só do ambiente
# (AI_PROVIDER, ANTHROPIC_API_KEY ou OPENROUTER_API_KEY, AI_MODEL_FAST, AI_MODEL_SMART).
# Sem chave, Ai.available? é falso e nenhuma tela mostra IA.
#
# Toda chamada passa por Ai.chat: confere a permissão (Permission#can_use_ai?), o limite do
# mês (Ai::Budget), escolhe o modelo pela tarefa, pede a resposta no idioma da pessoa e
# registra tokens e custo em AiUsage.
module Ai
  PROVIDERS = %w[anthropic openrouter].freeze
  # Modelo de cada tarefa: fast para extrair e classificar, smart para o que pede raciocínio.
  TASKS = { "import_mapping" => :fast }.freeze
  # Padrões quando AI_MODEL_FAST/AI_MODEL_SMART ficam vazios (IDs de cada provedor).
  DEFAULT_MODELS = {
    "anthropic" => { fast: "claude-haiku-5-5", smart: "claude-opus-5-5" },
    "openrouter" => { fast: "anthropic/claude-haiku-5.5", smart: "anthropic/claude-opus-5.5" }
  }.freeze
  LANGUAGES = { "pt-BR" => "Brazilian Portuguese", "en" => "English", "es" => "Spanish" }.freeze

  class Error < StandardError; end
  # Projeto desligado, leitor ou instância sem chave: a IA nem é chamada.
  class Unavailable < Error; end
  # O limite do mês do projeto já foi atingido.
  class OverBudget < Error; end
  # O provedor falhou (rede, chave inválida, resposta vazia).
  class Failed < Error; end

  Reply = Struct.new(:content, :model, :tokens_in, :tokens_out, :cost_cents, keyword_init: true)

  Config = Struct.new(:provider, :api_key, :fast, :smart, keyword_init: true) do
    def self.from_env(env = ENV)
      provider = env["AI_PROVIDER"].to_s.strip.downcase.presence
      provider ||= "anthropic" if env["ANTHROPIC_API_KEY"].present?
      provider ||= "openrouter" if env["OPENROUTER_API_KEY"].present?
      key = { "anthropic" => env["ANTHROPIC_API_KEY"], "openrouter" => env["OPENROUTER_API_KEY"] }[provider]
      defaults = DEFAULT_MODELS.fetch(provider, {})
      new(provider:, api_key: key.to_s.strip.presence,
          fast: env["AI_MODEL_FAST"].to_s.strip.presence || defaults[:fast],
          smart: env["AI_MODEL_SMART"].to_s.strip.presence || defaults[:smart])
    end

    def available? = PROVIDERS.include?(provider) && api_key.present? && fast.present? && smart.present?
    def model_for(task) = TASKS.fetch(task.to_s) == :smart ? smart : fast
  end

  class << self
    attr_writer :config, :client

    def config = @config ||= Config.from_env
    # Cliente que fala com o provedor. Os testes trocam por um falso (sem rede).
    def client = @client ||= RubyLlmClient.new
    def available? = config.available?

    # messages: [{ role: "user"|"assistant", content: "..." }] ou só prompt:.
    def chat(task:, project:, user:, prompt: nil, messages: nil, system: nil)
      raise ArgumentError, "tarefa desconhecida: #{task}" unless TASKS.key?(task.to_s)
      raise Unavailable unless Permission.new(user, project).can_use_ai?
      raise OverBudget if Budget.new(project).exceeded?

      model = config.model_for(task)
      messages ||= [ { role: "user", content: prompt.to_s } ]
      reply = client.call(config:, model:, instructions: [ system, language_instruction(user) ].compact.join("\n\n"), messages:)
      raise Failed, "resposta vazia" if reply.content.blank?

      cost = Pricing.cost_cents(reply.model || model, reply.tokens_in, reply.tokens_out, reported: reply.cost_cents)
      project.ai_usages.create!(user:, task: task.to_s, model: reply.model || model, tokens_in: reply.tokens_in.to_i, tokens_out: reply.tokens_out.to_i, cost_cents: cost)
      reply
    rescue Error, ArgumentError
      raise
    rescue StandardError => e
      raise Failed, e.message
    end

    def language_instruction(user)
      locale = user&.locale.presence || I18n.locale.to_s
      "Write every text meant for people in #{LANGUAGES.fetch(locale, LANGUAGES['pt-BR'])}."
    end
  end
end
