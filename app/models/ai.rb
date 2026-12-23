# Base de IA do Rumo, desligada por padrão. Provedor, chave e modelos vêm da interface
# (AiSetting, em Configurações › Sistema) ou, no que ela deixar vazio, do ambiente
# (AI_PROVIDER, ANTHROPIC_API_KEY ou OPENROUTER_API_KEY, AI_MODEL_FAST, AI_MODEL_SMART).
# A configuração é lida a cada chamada: mudar na tela vale sem reiniciar o servidor.
# Sem chave, Ai.available? é falso e nenhuma tela mostra IA.
#
# Toda chamada passa por Ai.chat: confere a permissão (Permission#can_use_ai?), o limite do
# mês (Ai::Budget), escolhe o modelo pela tarefa, pede a resposta no idioma da pessoa e
# registra tokens e custo em AiUsage.
#
# Embeddings (Ai.embed) vão sempre pelo OpenRouter, porque a Anthropic não tem: usam a chave
# do OpenRouter mesmo com o provedor anthropic, e o modelo de AI_MODEL_EMBED.
module Ai
  PROVIDERS = %w[anthropic openrouter].freeze
  # Modelo de cada tarefa: fast para extrair e classificar, smart para o que pede raciocínio.
  TASKS = { "import_mapping" => :fast }.freeze
  # Padrões quando AI_MODEL_FAST/AI_MODEL_SMART ficam vazios (IDs de cada provedor).
  DEFAULT_MODELS = {
    "anthropic" => { fast: "claude-haiku-5-5", smart: "claude-opus-5-5" },
    "openrouter" => { fast: "anthropic/claude-haiku-5.5", smart: "anthropic/claude-opus-5.5" }
  }.freeze
  # Embeddings: modelo padrão (OpenRouter) e o tamanho do vetor guardado (card_embeddings).
  # Modelos com dimensão ajustável (MRL) devolvem um vetor que pode ser cortado: o corte
  # é feito aqui, além de pedido ao provedor, porque nem todo provedor respeita o pedido.
  DEFAULT_EMBED_MODEL = "openai/text-embedding-3-large"
  EMBEDDING_DIMENSIONS = 1536
  EMBED_TASK = "card_embedding"
  # Vetor do texto digitado, para o aviso de repetido pelo sentido.
  QUERY_TASK = "similar_query"
  # Tarefas que entram no consumo (AiUsage).
  USAGE_TASKS = [ *TASKS.keys, EMBED_TASK, QUERY_TASK ].freeze
  LANGUAGES = { "pt-BR" => "Brazilian Portuguese", "en" => "English", "es" => "Spanish" }.freeze

  class Error < StandardError; end
  # Projeto desligado, leitor ou instância sem chave: a IA nem é chamada.
  class Unavailable < Error; end
  # O limite do mês do projeto já foi atingido.
  class OverBudget < Error; end
  # O provedor falhou (rede, chave inválida, resposta vazia).
  class Failed < Error; end

  Reply = Struct.new(:content, :model, :tokens_in, :tokens_out, :cost_cents, keyword_init: true)
  Embedded = Struct.new(:vector, :model, :tokens_in, :cost_cents, keyword_init: true)

  Config = Struct.new(:provider, :api_key, :fast, :smart, :embed_key, :embed_model, keyword_init: true) do
    # A da interface, se houver; senão a do ambiente.
    def self.effective(env = ENV) = (setting = AiSetting.current) ? from_setting(setting, env) : from_env(env)

    def self.from_env(env = ENV)
      provider = env["AI_PROVIDER"].to_s.strip.downcase.presence
      provider ||= "anthropic" if env["ANTHROPIC_API_KEY"].present?
      provider ||= "openrouter" if env["OPENROUTER_API_KEY"].present?
      build(provider, env_key(env, provider), env["AI_MODEL_FAST"], env["AI_MODEL_SMART"], embed_key: env_key(env, "openrouter"), embed_model: env["AI_MODEL_EMBED"])
    end

    # Campo a campo, o que foi salvo na interface vence; o vazio cai no ambiente.
    def self.from_setting(setting, env = ENV)
      provider = setting.provider
      build(provider, setting.key_for(provider).presence || env_key(env, provider),
            setting.model_fast.presence || env["AI_MODEL_FAST"], setting.model_smart.presence || env["AI_MODEL_SMART"],
            embed_key: setting.key_for("openrouter").presence || env_key(env, "openrouter"), embed_model: env["AI_MODEL_EMBED"])
    end

    def self.env_key(env, provider) = provider && env[AiSetting::ENV_KEYS[provider]]
    # Modelo que vale quando o campo fica vazio (o do ambiente ou o padrão do provedor).
    def self.default_models(provider, env = ENV) = build(provider, nil, env["AI_MODEL_FAST"], env["AI_MODEL_SMART"]).to_h.slice(:fast, :smart)

    def self.build(provider, key, fast, smart, embed_key: nil, embed_model: nil)
      defaults = DEFAULT_MODELS.fetch(provider, {})
      new(provider:, api_key: key.to_s.strip.presence,
          fast: fast.to_s.strip.presence || defaults[:fast], smart: smart.to_s.strip.presence || defaults[:smart],
          embed_key: embed_key.to_s.strip.presence, embed_model: embed_model.to_s.strip.presence || DEFAULT_EMBED_MODEL)
    end

    def available? = PROVIDERS.include?(provider) && api_key.present? && fast.present? && smart.present?
    def embeddings_available? = embed_key.present? && embed_model.present?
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

    # Vetor de significado do texto, com EMBEDDING_DIMENSIONS posições e norma 1. Roda em job,
    # sem pessoa: exige o projeto com IA ligada e a chave do OpenRouter, e respeita o limite
    # do mês. O consumo entra em AiUsage como card_embedding.
    # timeout: segundos de espera pelo provedor (nil usa o do cliente).
    def embed(text, project:, task: EMBED_TASK, timeout: nil)
      config = self.config
      raise Unavailable unless project.ai_enabled? && config.embeddings_available?
      raise OverBudget if Budget.new(project).exceeded?

      model = config.embed_model
      result = client.embed(config:, model:, text: text.to_s, dimensions: EMBEDDING_DIMENSIONS, timeout:)
      vector = fit(result.vector)
      cost = Pricing.cost_cents(result.model || model, result.tokens_in, 0, reported: result.cost_cents)
      project.ai_usages.create!(task:, model: result.model || model, tokens_in: result.tokens_in.to_i, cost_cents: cost)
      vector
    rescue Error
      raise
    rescue StandardError => e
      raise Failed, scrub(e.message)
    end

    # Vetor do texto do aviso de repetido: espera pouco e guarda por alguns minutos (por
    # modelo e texto), para a mesma frase não chamar o provedor de novo.
    def embed_query(text, project:)
      key = [ "ai/embed_query", config.embed_model, Digest::SHA256.hexdigest(text.to_s) ].join("/")
      Rails.cache.fetch(key, expires_in: Card::SIMILAR_QUERY_CACHE) do
        embed(text, project:, task: QUERY_TASK, timeout: Card::SIMILAR_QUERY_TIMEOUT)
      end
    end

    # Corta no tamanho guardado e normaliza (o corte de um modelo MRL tira a norma 1).
    def fit(vector)
      vector = Array(vector).first(EMBEDDING_DIMENSIONS).map(&:to_f)
      raise Failed, "vetor com #{vector.size} posições; esperado #{EMBEDDING_DIMENSIONS}" if vector.size < EMBEDDING_DIMENSIONS
      norm = Math.sqrt(vector.sum { _1 * _1 })
      raise Failed, "vetor nulo" if norm.zero?
      vector.map { _1 / norm }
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
      secrets = [ config.api_key, config.embed_key, *AiSetting::KEYS.keys.map { |p| setting&.key_for(p) }, *AiSetting::ENV_KEYS.values.map { |k| ENV[k] } ]
      secrets.compact_blank.uniq.reduce(text.to_s) { |msg, key| msg.gsub(key, "[FILTERED]") }.truncate(300)
    end

    def language_instruction(user)
      locale = user&.locale.presence || I18n.locale.to_s
      "Write every text meant for people in #{LANGUAGES.fetch(locale, LANGUAGES['pt-BR'])}."
    end
  end
end
