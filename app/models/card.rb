class Card < ApplicationRecord
  STAGE_KEYS = %w[idea planning executing measuring finished canceled].freeze
  STAGE_COLORS = %w[cinza azul dourado preto verde cinza].freeze
  HITS = %w[hit missed].freeze

  # Campos que entram no histórico, com o tipo do registro.
  # O rótulo vem das traduções (log.field.<campo>).
  TRACKED = {
    "title" => "campo", "impact" => "campo", "area_id" => "campo",
    "owner_id" => "pessoa", "exec_area_id" => "pessoa",
    "measure_start" => "prazo", "measure_end" => "prazo", "starts_on" => "prazo", "due_date" => "prazo",
    "kpi" => "meta", "goal" => "meta", "pivot" => "meta",
    "result_real" => "meta", "hit" => "meta",
    "impediments" => "acao", "delivery" => "acao",
    "evidence_data" => "meta", "learned" => "meta", "cancel_reason" => "acao",
    "ice_enabled" => "campo", "parent_id" => "campo",
    "estimate_hours" => "campo"
  }.freeze

  # Campos que entram no vetor de significado (CardEmbedding), além dos títulos das ideias.
  EMBEDDED_FIELDS = %w[title impact learned].freeze

  # Pular etapa no modo aviso sem justificativa. missing: o que ficaria para trás.
  class ReasonRequired < StandardError
    attr_reader :missing

    def initialize(missing)
      @missing = missing
      super("reason required")
    end
  end

  enum :stage, { idea: 0, planning: 1, executing: 2, measuring: 3, finished: 4, canceled: 5 }, validate: true

  belongs_to :project
  belongs_to :creator, class_name: "User", optional: true
  belongs_to :owner, class_name: "User", optional: true
  belongs_to :area, optional: true
  belongs_to :exec_area, class_name: "Area", optional: true
  belongs_to :origin_card, class_name: "Card", optional: true
  # Subtarefas em níveis: o filho é um card completo, do mesmo projeto do pai.
  belongs_to :parent, class_name: "Card", optional: true, inverse_of: :children
  has_many :children, -> { order(:position, :id) }, class_name: "Card", foreign_key: :parent_id, inverse_of: :parent, dependent: :nullify
  # Ideias (opções com ICE). A usada vira subtarefa, que guarda a ideia de origem (source_idea).
  has_many :solutions, -> { kept.order(:position, :id) }, dependent: :destroy
  belongs_to :source_idea, class_name: "Solution", foreign_key: :solution_id, optional: true, inverse_of: :subtask
  # 5 Porquês: a cadeia até a causa raiz (Why).
  has_many :whys, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :card
  # Removidas (ainda dá pra desfazer); saem junto quando o card é apagado.
  has_many :discarded_solutions, -> { discarded }, class_name: "Solution", dependent: :destroy
  has_many :comments, -> { order(:created_at) }, dependent: :destroy
  has_many :activity_logs, dependent: :nullify
  # Métricas da empresa que este card promete mover.
  has_many :card_metrics, dependent: :destroy
  # Cronômetro e horas lançadas (opcional; o tempo por etapa vem do histórico).
  has_many :time_entries, dependent: :delete_all
  # Ligações com outros cards (CardLink): saem deste card ou chegam nele.
  has_many :outgoing_links, class_name: "CardLink", foreign_key: :from_card_id, inverse_of: :from_card, dependent: :delete_all
  has_many :incoming_links, class_name: "CardLink", foreign_key: :to_card_id, inverse_of: :to_card, dependent: :delete_all

  # Vetor de significado (só em projeto com IA ligada).
  has_one :card_embedding, dependent: :delete

  inertia_broadcasts_to :project

  normalizes :title, :impact, :kpi, :goal, :pivot, :result_real, with: ->(v) { v.strip }

  validates :title, presence: true
  validates :hit, inclusion: { in: HITS }, allow_blank: true
  validate :references_belong_to_project
  validate :parent_without_cycle
  validate :due_after_start
  validate :source_idea_from_parent
  validates :estimate_hours, numericality: { greater_than_or_equal_to: 0, less_than: 100_000 }, allow_nil: true

  # Filho criado só com o pai (MCP) herda o projeto e a área dele e entra no fim da lista
  # de irmãos (a ordem dos filhos é a da lista de subtarefas).
  before_validation(on: :create) do
    next unless parent
    self.project_id ||= parent.project_id
    self.area_id ||= parent.area_id if parent.project_id == project_id
    self.position = (parent.children.maximum(:position) || -1) + 1 if parent.persisted?
  end

  # Mudou de pai (Mover para…): entra no fim da lista dos novos irmãos.
  before_validation(on: :update) do
    next unless parent_id_changed?
    siblings = parent ? parent.children : project.cards.roots
    self.position = (siblings.where.not(id:).maximum(:position) || -1) + 1
  end

  after_create :log_created
  after_update :log_field_changes
  after_commit :embed_later, on: %i[create update], if: -> { saved_changes.keys.intersect?(EMBEDDED_FIELDS) }

  scope :open, -> { where.not(stage: %i[finished canceled]) }
  scope :roots, -> { where(parent_id: nil) }

  # Aviso de card repetido: trigramas (pg_trgm) do título em minúsculas e sem acento.
  # A expressão é a mesma do índice index_cards_on_normalized_title_trgm.
  ACCENTS = [ "áàâãäéèêëíìîïóòôõöúùûüçñ", "aaaaaeeeeiiiiooooouuuucn" ].freeze
  NORMALIZED_TITLE = "translate(lower(cards.title), '#{ACCENTS[0]}', '#{ACCENTS[1]}')".freeze
  # Título parecido no todo (0.4 separa "sem aviso"/"sem nenhum aviso", 0.77, de
  # "Contratar fornecedor"/"Contrato escrito do zero", 0.18) ou o texto quase inteiro
  # dentro de um título maior (strict_word_similarity, para textos curtos).
  SIMILAR_MIN = 0.4
  SIMILAR_WORDS_MIN = 0.7
  # Finalizados entram só se mexidos há pouco; cancelados nunca.
  SIMILAR_RECENT = 90.days

  def self.normalize_for_similarity(text) = text.to_s.downcase.tr(*ACCENTS).squish.first(200)

  # Até `limit` cards do projeto com título parecido com o texto, do mais parecido ao menos.
  # Cada um vem com similarity (0 a 1). except: id ou ids que ficam de fora (o próprio card).
  def self.similar_to(project, text, except: nil, limit: 3)
    q = normalize_for_similarity(text)
    return none if q.length < 3
    score = sanitize_sql_array([ "GREATEST(similarity(#{NORMALIZED_TITLE}, :q), strict_word_similarity(:q, #{NORMALIZED_TITLE}))", { q: } ])
    similar_candidates(project, except)
      # % e %>> usam o índice GIN (limiares padrão 0.3 e 0.5, abaixo dos nossos); o corte fino vem depois.
      .where("#{NORMALIZED_TITLE} % :q OR #{NORMALIZED_TITLE} %>> :q", q:)
      .where("similarity(#{NORMALIZED_TITLE}, :q) >= :min OR strict_word_similarity(:q, #{NORMALIZED_TITLE}) >= :words",
             q:, min: SIMILAR_MIN, words: SIMILAR_WORDS_MIN)
      .select("cards.*", "#{score} AS similarity")
      .order(Arel.sql("#{score} DESC"), :id)
      .limit(limit)
  end

  # Onde se procura repetido: o projeto, sem cancelados e sem finalizados antigos.
  def self.similar_candidates(project, except = nil)
    where(project:).where.not(id: Array(except).compact)
      .where.not(stage: :canceled)
      .where("cards.stage <> :done OR cards.updated_at >= :since", done: stages[:finished], since: SIMILAR_RECENT.ago)
  end

  # Pelo sentido: similaridade de cosseno mínima entre o vetor do texto e o do card.
  # Valor inicial; calibrar com pares reais (repetidos e não) quando houver vetores.
  SIMILAR_MEANING_MIN = 0.55
  # Aviso enquanto se digita: o provedor tem pouco tempo e o vetor do texto fica guardado
  # um pouco, para a mesma frase não chamar de novo.
  SIMILAR_QUERY_TIMEOUT = 4
  SIMILAR_QUERY_CACHE = 10.minutes
  SimilarMatch = Struct.new(:card, :similarity, :source)

  # Aviso de repetido completo: título (trigramas, sempre) e, em projeto com IA e vetores,
  # sentido (embeddings). Cada card fica com a maior nota e a origem dela (title ou meaning).
  # Sem IA, sem vetores ou com o provedor falhando, é só o título.
  def self.find_similar(project, text, except: nil, limit: 3)
    found = similar_to(project, text, except:, limit:).map { SimilarMatch.new(_1, _1.similarity.to_f, "title") }
    similar_by_text_meaning(project, text, except:, limit:).each do |match|
      same = found.find { _1.card.id == match.card.id }
      if same.nil? then found << match
      elsif match.similarity > same.similarity then same.similarity, same.source = match.similarity, "meaning"
      end
    end
    found.sort_by { [ -_1.similarity, _1.card.id ] }.first(limit)
  end

  def self.similar_by_text_meaning(project, text, except: nil, limit: 3)
    q = text.to_s.squish
    return [] if normalize_for_similarity(q).length < 3 || !project.ai_enabled? || !Ai.config.embeddings_available?
    scope = CardEmbedding.joins(:card).merge(similar_candidates(project, except))
    return [] unless scope.exists?
    vector = Ai.embed_query(q, project:)
    scope.nearest_neighbors(:embedding, vector, distance: "cosine").includes(:card).first(limit)
      .map { SimilarMatch.new(_1.card, 1 - _1.neighbor_distance, "meaning") }
      .select { _1.similarity >= SIMILAR_MEANING_MIN }
  rescue Ai::Error => e
    Rails.logger.info("aviso de repetido sem o sentido: #{e.class.name.demodulize}")
    []
  end

  def stage_number = self.class.stages.fetch(stage)
  def stage_name = project.stage_name(stage_number)
  # Nota ligada no card (ice_enabled: nil segue o projeto). O método vem sempre do projeto.
  def scored? = ice_enabled.nil? ? project.scored? : ice_enabled

  # Ideias ainda não escolhidas (a usada vira subtarefa e sai da lista).
  def ideas = solutions.reject(&:in_use)
  # Subtarefas: filhos não cancelados. As que vieram de ideias contam nas travas de etapa.
  def live_children = children.reject(&:canceled?)
  def open_children = live_children.reject(&:finished?)
  def idea_subtasks = live_children.select(&:solution_id)

  # Estimativa digitada como tempo ("1h30", "45min", "1,5"); o que não dá pra ler
  # segue como texto e cai na validação de número.
  def estimate_hours=(value)
    super(value.is_a?(String) && value.strip.present? ? (Duration.hours(value) || value) : value)
  end

  # Métricas das Metas que o card promete mover (propostas ainda não contam).
  def linked_metrics = card_metrics.reject(&:proposed?)

  # A nota do card é a da melhor ideia (inclusive as já usadas), no método do projeto.
  def best_solution = solutions.max_by(&:score)
  def score = best_solution&.score || 0
  def decision = best_solution&.decision || "none"
  # Nota da subtarefa: a da ideia de origem.
  def idea_score = source_idea&.score

  # Prazo próprio do card ou o mais próximo das subtarefas abertas (senão, das finalizadas).
  def due_on
    return due_date if due_date
    (open_children.presence || live_children).filter_map(&:due_date).min
  end

  # Progresso: cada subtarefa não cancelada pesa 1 e conta como feita ao finalizar.
  def progress = [ live_children.count(&:finished?), live_children.size ]

  # Ids de todos os filhos, netos etc. (para barrar ciclos).
  def descendant_ids
    ids = []
    level = [ id ]
    ids += level while (level = Card.where(parent_id: level).pluck(:id) - ids - [ id ]).any?
    ids
  end

  # Do pai mais próximo até a raiz.
  def ancestors
    list = []
    node = parent
    while node && list.exclude?(node) && node != self
      list << node
      node = node.parent
    end
    list
  end

  # O que falta para avançar de etapa. Cada item: { key:, ok:, field:, params: }.
  # O texto vem das traduções (req.<key>), no servidor e no cliente.
  # at: a etapa conferida (para saber o que fica para trás ao pular etapas).
  def requirements(today = Date.current, at: stage)
    req = ->(key, ok, field = nil, params = {}) { { key:, ok: !!ok, field:, params: } }
    # Predecessoras abertas travam começar (Planejamento → Executando) e terminar
    # (Em medição → Finalizado), em qualquer fluxo; quem decide a força é o lock_mode.
    links = case at
    when "planning" then [ req.("blocked_by", start_blockers.empty?) ]
    when "measuring" then [ req.("blocked_finish", finish_blockers.empty?) ]
    else []
    end
    # Tarefas andam livres entre as etapas.
    return links if project.tasks?
    idea = [ req.("problem", title.present?, "title"), req.("impact", impact.present?, "impact"), req.("area", area_id.present?, "area_id") ]
    # Escolher a solução é usar uma ideia: ela vira subtarefa, com responsável e prazo próprios.
    used = idea_subtasks
    case at
    when "idea"
      # Sem nota no card (priorização desligada), a nota não é exigida.
      (scored? ? idea + [ req.("idea_scored", score.positive?) ] : idea) + root_cause_requirements(req)
    when "planning"
      [
        req.("choose_solution", used.any?),
        req.("solutions_owner_due", used.any? && used.all? { |s| s.owner_id && s.due_on }),
        req.("owner", owner_id.present?, "owner_id"),
        req.("exec_area", exec_area_id.present?, "exec_area_id")
      ] + outcome_requirements(req) + links
    when "executing"
      [ req.("finish_solutions", used.any? && used.all?(&:finished?)), req.("delivery", delivery.present?, "delivery") ]
    when "measuring"
      # Esperar o fim da medição só trava no modo trava; nos outros dá pra fechar antes.
      over = project.lock_strict? && root? ? [ req.("measure_over", measure_end.present? && today >= measure_end, nil, { date: measure_end&.iso8601 }) ] : []
      over + [ req.("result", result_real.present?, "result_real"), req.("hit", hit.present?, "hit") ] + links
    else
      []
    end
  end

  # Resultado esperado (métrica, valor esperado e medição): só no card raiz. A subtarefa
  # mede pelo pai. KPI vale pelo texto (legado) ou por uma métrica das Metas ligada.
  def outcome_requirements(req)
    return [] unless root?
    [
      req.("kpi", kpi.present? || linked_metrics.any?, "kpi"),
      req.("goal", goal.present?, "goal"),
      req.("measure_start", measure_start.present?, "measure_start"),
      req.("measure_end", measure_end.present? && (measure_start.blank? || measure_end >= measure_start), "measure_end")
    ]
  end

  # Causa raiz (5 Porquês): só no card raiz e com a opção do projeto ligada.
  def root_cause_requirements(req)
    project.require_root_cause? && root? ? [ req.("root_cause", root_why.present?, "root_cause") ] : []
  end

  def root? = parent_id.nil?

  # Causa raiz: o porquê marcado ou, sem marca, o último.
  def root_why = whys.find(&:root) || whys.last
  def root_cause = root_why&.body

  # Próximo porquê da cadeia (até Why::LIMIT), com o registro no histórico.
  def add_why!(body)
    transaction do
      why = whys.create!(body:, position: whys.size)
      log!(kind: "acao", what: "why.added", from: why.number, to: why.body)
      why
    end
  end

  def missing(today = Date.current) = requirements(today).reject { |r| r[:ok] }

  def missing_text(today = Date.current)
    missing(today).map { |r| I18n.t("req.#{r[:key]}", date: Fmt.date(r[:params][:date])) }.to_sentence
  end

  # O que falta em cada etapa do caminho até target (o que fica para trás ao pular).
  def missing_until(target, today = Date.current)
    (stage_number...target.to_i).flat_map { |n| requirements(today, at: STAGE_KEYS[n]).reject { it[:ok] } }.uniq { it[:key] }
  end

  # Modo trava: avança uma etapa por vez enquanto os requisitos permitirem.
  # Aviso e livre: vai direto; no aviso, pular requisito pede justificativa.
  # O que ficou para trás entra no histórico (stage.skip). Voltar é sempre direto.
  # Retorna a etapa em que o card parou.
  def move_to!(target, reason: nil)
    target = target.to_i
    return stage_number if canceled? || target == stage_number || !target.between?(0, 4)

    transaction do
      if target < stage_number
        change_stage!(target)
      elsif project.lock_strict?
        change_stage!(stage_number + 1) while stage_number < target && missing.empty?
      else
        skipped = missing_until(target)
        reason = reason.to_s.strip.presence
        raise ReasonRequired, skipped if skipped.any? && project.lock_warn? && !reason
        change_stage!(target)
        log!(kind: "etapa", what: "stage.skip", from: skipped.map { it[:key] }.join(","), to: reason, stage: target) if skipped.any?
      end
    end
    stage_number
  end

  # with_children: cancela junto os filhos ainda abertos (e os filhos deles).
  # Subtarefa que veio de uma ideia, ao ser cancelada, devolve a ideia para a lista.
  def cancel!(reason, with_children: false)
    transaction do
      children.open.each { it.cancel!(reason, with_children: true) } if with_children
      update!(cancel_reason: reason.to_s.strip.presence || "—")
      change_stage!(5)
      reload_source_idea&.release!
    end
  end

  # Reabre como Ideia ou, no "Desfazer", na etapa de antes do cancelamento.
  # Subtarefa de ideia reaberta volta a usar a ideia.
  def reopen!(to: 0)
    return unless canceled?
    transaction do
      change_stage!(to.to_i.clamp(0, 4))
      reload_source_idea&.claim!
    end
  end

  # Caixinha da subtarefa: marcar finaliza (vai para Finalizado sem passar pelas travas,
  # em qualquer fluxo); desmarcar volta para a etapa de antes (a do histórico).
  def check!(done = !finished?)
    return self if canceled? || done == finished?
    transaction { change_stage!(done ? 4 : stage_before_finish) }
    self
  end

  # A etapa de antes da última ida para Finalizado (sem registro: Ideia).
  def stage_before_finish
    activity_logs.where(what: "stage", to_value: self.class.stages[:finished].to_s).reorder(seq: :desc).pick(:from_value).to_i
  end

  # Nova subtarefa, no fim da lista de filhos. Herda área (e projeto) do pai.
  def add_subtask!(attrs = {}, creator: Current.user, **fields)
    attrs = attrs.to_h.symbolize_keys.merge(fields).slice(:title, :impact, :owner_id, :starts_on, :due_date, :stage, :ice_enabled, :solution_id)
    project.create_card!(attrs.merge(parent_id: id, area_id:).compact, creator:)
  end

  # Ordem manual das subtarefas (irmãs): recebe os ids na nova ordem.
  def reorder_children!(ids)
    ids = Array(ids).map(&:to_i)
    transaction { children.where(id: ids).find_each { |k| k.update_columns(position: ids.index(k.id), updated_at: Time.current) } }
    touch
  end

  # A etapa de antes vem do histórico (o último registro de ida para Cancelado).
  def stage_before_cancel
    activity_logs.where(what: "stage", to_value: self.class.stages[:canceled].to_s).reorder(seq: :desc).pick(:from_value).to_i
  end

  # Quem criou, é responsável pelo card, pelo card de cima ou por alguma subtarefa dele.
  def participant?(user)
    owner_id == user.id || creator_id == user.id || parent&.owner_id == user.id || children.any? { it.owner_id == user.id } ||
      solutions.any? { it.assigned_to?(user) }
  end

  def member_ids_in(ids) = Array(ids).map(&:to_i) & project.memberships.pluck(:user_id)

  # Nova ideia, com o registro no histórico.
  def add_solution!(attrs)
    transaction do
      sol = solutions.create!(attrs.to_h.merge(position: solutions.size))
      log!(kind: "acao", what: "idea.created", to: sol.title, solution: sol)
      sol
    end
  end

  # Ligações

  def links = outgoing_links.to_a + incoming_links.to_a

  # Predecessoras que ainda impedem começar (fs, ss) ou terminar (ff, sf).
  def start_blockers = incoming_links.select { it.start? && it.blocking? }
  def finish_blockers = incoming_links.select { !it.start? && it.blocking? }

  # O que impede o próximo passo: começar, antes de Executando; terminar, depois.
  def blocked_by
    return [] if finished? || canceled?
    stage_number < 2 ? start_blockers : finish_blockers
  end

  def blocked? = blocked_by.any?

  # kind: blocks (este bloqueia other), blocked_by (other bloqueia este), relates ou duplicates.
  # Quem chama confere a permissão nos dois cards.
  def link_to!(other, kind:, dependency: nil, lag_days: 0)
    back = kind.to_s == "blocked_by"
    from, to = back ? [ other, self ] : [ self, other ]
    transaction do
      link = CardLink.create!(from_card: from, to_card: to, kind: back ? "blocks" : kind.to_s, dependency:, lag_days:, creator: Current.user)
      link.log!("link.created")
      link
    end
  end

  # Carrega de uma vez as ligações que chegam nos cards e nas predecessoras deles (em qualquer
  # nível, pelos bloqueios) com as datas de cada card: earliest_dates sobe a cadeia sem
  # consultar card a card. Duas consultas, qualquer que seja o número de cards ou a profundidade.
  UPSTREAM_LINKS = <<~SQL.freeze
    WITH RECURSIVE up(card_id) AS (
      SELECT unnest(ARRAY[?]::bigint[])
      UNION
      SELECT l.from_card_id FROM card_links l JOIN up ON l.to_card_id = up.card_id WHERE l.kind = 'blocks'
    )
    SELECT card_links.* FROM card_links WHERE to_card_id IN (SELECT card_id FROM up) ORDER BY id
  SQL

  def self.with_dependencies(cards)
    cards = cards.to_a
    return cards if cards.empty?
    links = CardLink.find_by_sql([ UPSTREAM_LINKS, cards.map(&:id) ])
    by_id = cards.index_by(&:id)
    missing = (links.map(&:from_card_id) + links.map(&:to_card_id)).uniq - by_id.keys
    by_id.merge!(where(id: missing).index_by(&:id)) if missing.any?
    incoming = links.group_by(&:to_card_id)
    links.each do |l|
      l.association(:from_card).target = by_id[l.from_card_id]
      l.association(:to_card).target = by_id[l.to_card_id]
    end
    # A consulta trouxe todas as ligações de quem está na cadeia, inclusive "nenhuma".
    upstream = by_id.keys & (cards.map(&:id) + links.select(&:blocks?).map(&:from_card_id))
    upstream.each { by_id[it].association(:incoming_links).target = incoming.fetch(it, []) }
    cards
  end

  # Datas mais cedo pelas dependências (para o Gantt): só calcula, não muda nada.
  # Usa as datas de cada predecessora (ou as mais cedo dela, o que for depois) e
  # mantém a duração deste card. nil quando nenhuma dependência tem data.
  # fs: começa no dia seguinte ao fim + folga; ss: no início + folga;
  # ff/sf: termina no fim/início + folga.
  def earliest_dates(memo = {})
    return memo[id] if memo.key?(id)
    memo[id] = nil
    span = starts_on && due_date ? (due_date - starts_on).to_i : 0
    limits = incoming_links.select(&:blocks?).filter_map do |l|
      next if l.from_card.canceled?
      ps, pf = l.from_card.planned_dates(memo)
      case l.dependency
      when "fs" then pf && pf + 1 + l.lag_days
      when "ss" then ps && ps + l.lag_days
      when "ff" then pf && pf + l.lag_days - span
      when "sf" then ps && ps + l.lag_days - span
      end
    end
    start = limits.max
    memo[id] = start && { starts_on: start, due_date: start + span, conflict: !!starts_on && starts_on < start }
  end

  # Início e fim que valem para as sucessoras: o planejado ou o mais cedo, o que for depois.
  # Só uma das datas: o card conta como um dia.
  def planned_dates(memo = {})
    early = earliest_dates(memo)
    s = [ starts_on, early&.dig(:starts_on) ].compact.max
    f = [ due_date, early&.dig(:due_date) ].compact.max
    [ s || f, f || s ]
  end

  # Sucessoras diretas e indiretas pelas ligações de bloqueio, das mais próximas às mais distantes.
  def successors
    seen = []
    level = [ id ]
    while (level = CardLink.blocking.where(from_card_id: level).pluck(:to_card_id).uniq - seen - [ id ]).any?
      seen += level
    end
    Card.with_dependencies(Card.where(id: seen).includes(:project)).sort_by { seen.index(it.id) }
  end

  # Novo plano das sucessoras abertas que ficariam antes do que as dependências permitem:
  # cada uma vai para as datas mais cedo (Card#earliest_dates), mantendo a duração.
  # Só calcula; quem aplica é push_dependents!. Card só com uma data muda só ela.
  def dependents_plan
    memo = {}
    successors.filter_map do |c|
      next if c.finished? || c.canceled? || !(c.starts_on || c.due_date)
      early = c.earliest_dates(memo)
      next unless early && ((c.starts_on && c.starts_on < early[:starts_on]) || (c.due_date && c.due_date < early[:due_date]))
      dates = { starts_on: early[:starts_on], due_date: early[:due_date] }
      dates.delete(:starts_on) unless c.starts_on
      dates.delete(:due_date) unless c.due_date
      { card: c, **dates }
    end
  end

  # Empurra as sucessoras numa transação; cada mudança entra no histórico do próprio card.
  # Quem chama confere a permissão em cada card do plano.
  def push_dependents!(plan = dependents_plan)
    transaction { plan.each { |p| p[:card].update!(p.except(:card)) } }
    plan.map { it[:card] }
  end

  # Vetor de significado: só em projeto com IA ligada e com a chave do OpenRouter.
  def embeddable? = project.ai_enabled? && Ai.config.embeddings_available?
  def embed_later = (CardEmbeddingJob.perform_later(self) if embeddable?)

  # O texto que vira vetor: título, impacto, aprendizado e as ideias da lista.
  def embedding_text
    [ title, impact, learned, *solutions.map(&:title) ].compact_blank.map(&:squish).join("\n")
  end

  # Cards do mesmo projeto com o sentido mais próximo (precisa dos vetores já gerados).
  def similar_by_meaning(limit: 5)
    return Card.none unless card_embedding
    ids = CardEmbedding.joins(:card).where(cards: { project_id: }).where.not(card_id: id)
                       .nearest_neighbors(:embedding, card_embedding.embedding, distance: "cosine").first(limit).map(&:card_id)
    Card.where(id: ids).in_order_of(:id, ids)
  end

  def log!(kind:, what:, from: nil, to: nil, solution: nil, stage: nil)
    ActivityLog.record!(card: self, kind:, what:, from:, to:, solution:, stage:)
  end

  private
    def change_stage!(target)
      from = stage_number
      update_columns(stage: target, updated_at: Time.current)
      log!(kind: "etapa", what: "stage", from: from, to: target, stage: target)
      project.touch
    end

    def log_created
      log!(kind: "etapa", what: "created", to: stage_number, stage: stage_number)
      parent&.log!(kind: "acao", what: "child.created", to: title)
    end

    def log_field_changes
      (saved_changes.keys & TRACKED.keys).each do |field|
        before, after = saved_changes[field].map { |v| raw(field, v) }
        next if before == after
        log!(kind: TRACKED[field], what: "field.#{field}", from: before, to: after)
      end
    end

    # Valores neutros: nomes de pessoas e áreas, datas ISO, textos como digitados.
    def raw(field, value)
      case field
      when "area_id", "exec_area_id" then Area.find_by(id: value)&.name.to_s
      when "owner_id" then User.find_by(id: value)&.name.to_s
      when "measure_start", "measure_end", "starts_on", "due_date" then value&.to_date&.iso8601.to_s
      # Pai pelo título, como digitado.
      when "parent_id" then Card.find_by(id: value)&.title.to_s
      # nil (segue o projeto) fica vazio; true/false como texto.
      when "ice_enabled" then value.nil? ? "" : value.to_s
      # Horas sem zeros à toa ("8", "1.5").
      when "estimate_hours" then value&.to_d&.then { it.frac.zero? ? it.to_i.to_s : it.to_s("F") }.to_s
      else value.to_s
      end
    end

    # Área, card de origem e responsável precisam ser do mesmo projeto.
    def references_belong_to_project
      # Id que não existe conta como de fora do projeto (senão a chave estrangeira estoura no banco).
      [ [ area_id, area ], [ exec_area_id, exec_area ] ].each do |id, a|
        errors.add(:base, :area_from_other_project) if id && (a.nil? || a.project_id != project_id)
      end
      errors.add(:origin_card, :other_project) if origin_card_id && (origin_card.nil? || origin_card.project_id != project_id)
      errors.add(:owner, :not_member) if owner_id_changed? && owner_id && !project.memberships.exists?(user_id: owner_id)
    end

    # Pai do mesmo projeto, e nunca o próprio card nem um descendente dele.
    def parent_without_cycle
      return unless parent_id
      return errors.add(:parent, :other_project) if parent.nil? || parent.project_id != project_id
      errors.add(:parent, :cycle) if parent_id == id || (persisted? && parent_id_changed? && descendant_ids.include?(parent_id))
    end

    def due_after_start
      errors.add(:due_date, :before_start) if starts_on && due_date && due_date < starts_on
    end

    # A ideia de origem é uma ideia do card de cima.
    def source_idea_from_parent
      errors.add(:solution_id, :invalid) if solution_id && (source_idea.nil? || source_idea.card_id != parent_id)
    end
end
