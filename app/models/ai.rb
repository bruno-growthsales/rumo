# Base de IA do Rumo, desligada por padrão. Provedor, chave e modelos vêm da interface
# (AiSetting, em Configurações › Sistema) ou, no que ela deixar vazio, do ambiente
# (AI_PROVIDER, ANTHROPIC_API_KEY ou OPENROUTER_API_KEY, AI_MODEL_FAST, AI_MODEL_SMART).
# A configuração é lida a cada chamada: mudar na tela vale sem reiniciar o servidor.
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
    # A da interface, se houver; senão a do ambiente.
    def self.effective(env = ENV) = (setting = AiSetting.current) ? from_setting(setting, env) : from_env(env)

    def self.from_env(env = ENV)
      provider = env["AI_PROVIDER"].to_s.strip.downcase.presence
      provider ||= "anthropic" if env["ANTHROPIC_API_KEY"].present?
      provider ||= "openrouter" if env["OPENROUTER_API_KEY"].present?
      build(provider, env_key(env, provider), env["AI_MODEL_FAST"], env["AI_MODEL_SMART"])
    end

    # Campo a campo, o que foi salvo na interface vence; o vazio cai no ambiente.
    def self.from_setting(setting, env = ENV)
      provider = setting.provider
      build(provider, setting.key_for(provider).presence || env_key(env, provider),
            setting.model_fast.presence || env["AI_MODEL_FAST"], setting.model_smart.presence || env["AI_MODEL_SMART"])
    end

    def self.env_key(env, provider) = provider && env[AiSetting::ENV_KEYS[provider]]
    # Modelo que vale quando o campo fica vazio (o do ambiente ou o padrão do provedor).
    def self.default_models(provider, env = ENV) = build(provider, nil, env["AI_MODEL_FAST"], env["AI_MODEL_SMART"]).to_h.slice(:fast, :smart)

    def self.build(provider, key, fast, smart)
      defaults = DEFAULT_MODELS.fetch(provider, {})
      new(provider:, api_key: key.to_s.strip.presence,
          fast: fast.to_s.strip.presence || defaults[:fast], smart: smart.to_s.strip.presence || defaults[:smart])
    end

    def available? = PROVIDERS.include?(provider) && api_key.present? && fast.present? && smart.present?
    def model_for(task) = TASKS.fetch(task.to_s) == :smart ? smart : fast
  end

  class << self
    attr_writer :config, :client

    # Os testes fixam uma configuração com Ai.config=; fora deles, a efetiva a cada chamada.
    def config = @config || Config.effective
    # Cliente que fala com o provedor. Os testes trocam por um falso (sem rede).
    def client = @client ||= RubyLlmClient.new
    def available? = config.available?

    # messages: [{ role: "user"|"assistant", content: "..." }] ou só prompt:.
    def chat(task:, project:, user:, prompt: nil, messages: nil, system: nil)
      raise ArgumentError, "tarefa desconhecida: #{task}" unless TASKS.key?(task.to_s)
      raise Unavailable unless Permission.new(user, project).can_use_ai?
      raise OverBudget if Budget.new(project).exceeded?

      config = self.config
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
      raise Failed, scrub(e.message)
    end

    # Chamada mínima com a configuração em uso, para o "Testar conexão". Devolve nil se o
    # provedor respondeu, ou o erro (sem a chave).
    def ping
      config = self.config
      raise Unavailable unless config.available?
      client.call(config:, model: config.fast, instructions: nil, messages: [ { role: "user", content: "ping" } ], max_tokens: 5)
      nil
    rescue Unavailable
      raise
    rescue StandardError => e
      scrub("#{e.class.name.demodulize}: #{e.message}")
    end

    # Tira de um texto qualquer chave conhecida (da interface ou do ambiente) antes de mostrar.
    # Corta depois de filtrar, para não sobrar pedaço de chave.
    def scrub(text)
      setting = AiSetting.current
      secrets = [ config.api_key, *AiSetting::KEYS.keys.map { |p| setting&.key_for(p) }, *AiSetting::ENV_KEYS.values.map { |k| ENV[k] } ]
      secrets.compact_blank.uniq.reduce(text.to_s) { |msg, key| msg.gsub(key, "[FILTERED]") }.truncate(300)
    end

    def language_instruction(user)
      locale = user&.locale.presence || I18n.locale.to_s
      "Write every text meant for people in #{LANGUAGES.fetch(locale, LANGUAGES['pt-BR'])}."
    end
  end
end
