class Project < ApplicationRecord
  ICE_MODES = %w[media produto].freeze
  # problems: etapas com travas (o que falta para avançar); tasks: tarefas que andam livres.
  FLOWS = %w[problems tasks].freeze
  # Travas de etapa: strict só avança com o que a etapa pede; warn deixa pular com
  # justificativa (vai pro histórico); free deixa pular sem pedir nada.
  LOCK_MODES = %w[strict warn free].freeze
  TEMPLATES = %w[company digital_product event campaign tasks blank].freeze
  STAGE_COLORS = %w[cinza azul dourado verde terracota preto].freeze
  LIST_COLUMNS = %w[etapa ice decisao who due progresso area goal].freeze
  DEFAULT_LIST_COLUMNS = %w[etapa ice decisao who due progresso area].freeze
  # Critérios da priorização: cada projeto pode dar o nome do que prioriza (vazio = tradução padrão).
  # reach e effort são do RICE (effort também do WSJF); urgency e risk_reduction, do WSJF.
  ICE_KEYS = %w[impact confidence ease reach effort urgency risk_reduction].freeze

  # Membros são só os que aceitaram; convites pendentes não aparecem nem recebem nada
  has_many :memberships, -> { accepted }, dependent: :destroy
  has_many :invitations, -> { pending }, class_name: "Membership", dependent: :destroy
  has_many :users, through: :memberships
  has_many :areas, -> { order(:position, :name) }, dependent: :destroy
  has_many :cards, dependent: :destroy
  has_many :activity_logs, -> { order(:seq) }, dependent: :delete_all
  has_many :ai_usages, dependent: :delete_all

  validates :name, presence: true
  validates :ice_mode, inclusion: { in: ICE_MODES }
  enum :prioritization, Prioritization::METHODS.index_by(&:itself), prefix: :prioritized_by, validate: true
  validates :flow, inclusion: { in: FLOWS }
  # Dias sem atividade em Executando até pedir atualização de status.
  validates :ai_monthly_limit_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validates :status_stale_days, numericality: { only_integer: true, in: 1..60 }
  enum :lock_mode, LOCK_MODES.index_by(&:itself), prefix: :lock, validate: true
  validate :board_shape

  after_update :log_prioritization, if: :saved_change_to_prioritization?
  # Ligar ou desligar a IA vai para o histórico: decide se dados saem para um provedor externo.
  after_update :log_ai_enabled, if: :saved_change_to_ai_enabled?
  # Ligou a IA: gera o vetor de significado de cada card (os já gerados não recalculam).
  after_commit :embed_cards_later, on: :update, if: -> { saved_change_to_ai_enabled? && ai_enabled? }

  # Nome de coluna vazio volta para a tradução padrão: não fica guardado.
  normalizes :board, with: ->(b) { normalize_board(b) }

  # Áreas iniciais vêm traduzidas no idioma de quem cria o projeto.
  def self.create_from_template!(name:, template:, admin:)
    transaction do
      key = TEMPLATES.include?(template) ? template : "blank"
      # O modelo "Tarefas" já começa sem travas e sem priorização.
      project = key == "tasks" ? create!(name:, flow: "tasks", prioritization: "none", lock_mode: "free") : create!(name:)
      Array(I18n.t("templates.#{key}.areas")).each_with_index do |area, i|
        project.areas.create!(name: area, position: i)
      end
      project.memberships.create!(user: admin, role: "admin", accepted_at: Time.current)
      project
    end
  end

  def self.normalize_board(board)
    board = board.to_h.deep_stringify_keys
    %w[column_names ice_names].each do |key|
      names = board[key]
      board = board.merge(key => names.transform_values { it.to_s.strip }.compact_blank) if names.is_a?(Hash)
    end
    board
  end

  def tasks? = flow == "tasks"

  # Priorização ligada no projeto. Card com a nota ligada num projeto sem método usa o ICE.
  def scored? = !prioritized_by_none?
  def scoring_method = scored? ? prioritization : "ice"

  # Nota e decisão de uma ideia (Solution#values) no método do projeto.
  def score_of(values) = Prioritization.score(scoring_method, values, mode: ice_mode)
  def decision_of(values) = Prioritization.decision(scoring_method, values, mode: ice_mode, cuts: rank_cuts)

  # Cortes do RICE e do WSJF pelas notas das ideias dos cards abertos do projeto (guardados por instância).
  def rank_cuts
    return nil unless Prioritization::RANKED.include?(scoring_method)
    keys = %i[impact confidence reach effort urgency risk_reduction]
    @rank_cuts ||= Prioritization.rank_cuts(
      Solution.kept.joins(:card).merge(Card.open).where(cards: { project_id: id })
              .pluck(*keys.map { Solution.arel_table[it] })
              .map { Prioritization.score(scoring_method, keys.zip(it).to_h) }
    ) || []
  end

  # O que o cliente precisa para calcular nota e decisão como o servidor.
  def prio_payload
    { method: scoring_method, mode: ice_mode, cuts: rank_cuts.presence }
  end

  # Card pode pular etapas e nascer em qualquer uma (fora do modo trava).
  def free_stages? = tasks? || !lock_strict?

  # Card novo na etapa Ideia (ou na escolhida, se o projeto deixa pular etapas);
  # com idea, já nasce com a primeira ideia (ou subtarefa).
  def create_card!(attrs, creator:, idea: nil)
    attrs = attrs.to_h.with_indifferent_access
    stage = free_stages? ? attrs.delete(:stage).to_i.clamp(0, 4) : 0
    attrs.delete(:stage)
    transaction do
      card = cards.create!(attrs.merge(creator:, stage:, position: cards.where(stage:).count))
      if idea.present? && idea[:title].present?
        # Nas tarefas, a primeira parte é uma subtarefa (card filho); nos problemas, uma ideia.
        tasks? ? create_card!({ title: idea[:title], parent_id: card.id, area_id: card.area_id }, creator:) : card.add_solution!(idea)
      end
      card
    end
  end

  # Nome personalizado da etapa, se houver; senão, nil (o cliente usa a tradução).
  def custom_stage_name(n) = board.dig("stages", n, "name").presence
  def stage_name(n) = custom_stage_name(n) || I18n.t("stages.#{Card::STAGE_KEYS[n]}")
  def stage_color(n) = board.dig("stages", n, "color").presence || Card::STAGE_COLORS[n]
  def list_columns = board["list_columns"].presence || DEFAULT_LIST_COLUMNS
  def column_names = board["column_names"].to_h.slice(*LIST_COLUMNS)
  def ice_names = board["ice_names"].to_h.slice(*ICE_KEYS)

  def board_payload
    {
      stages: 5.times.map { |n| { name: custom_stage_name(n), color: stage_color(n) } },
      listColumns: list_columns,
      columnNames: column_names,
      iceNames: ice_names
    }
  end

  # Confere a cadeia de hashes do histórico inteiro.
  def activity_intact?
    prev = ""
    activity_logs.each_with_index.all? do |log, i|
      ok = log.seq == i + 1 && log.digest == log.compute_digest(prev)
      prev = log.digest
      ok
    end
  end

  # Limite mensal de IA na tela é em dólares (com centavos); no banco, centavos. Vazio = sem limite.
  def ai_monthly_limit_usd = ai_monthly_limit_cents && ai_monthly_limit_cents / 100.0
  def ai_monthly_limit_usd=(value)
    usd = value.to_s.tr(",", ".").strip
    self.ai_monthly_limit_cents = usd.blank? ? nil : (Float(usd, exception: false)&.*(100))&.round || -1
  end

  def activity_head = activity_logs.reorder(seq: :desc).first

  # Notas mudam quando as ideias mudam: os cortes do RICE e do WSJF são recalculados.
  def reload(*)
    @rank_cuts = nil
    super
  end

  private
    # Troca de método entra no histórico do projeto (sem card), com as chaves dos métodos.
    def embed_cards_later = cards.find_each(&:embed_later)

    def log_ai_enabled
      from, to = saved_change_to_ai_enabled
      ActivityLog.record!(project: Project.find(id), kind: "campo", what: "project.ai_enabled", from: from.to_s, to: to.to_s)
    end

    def log_prioritization
      from, to = saved_change_to_prioritization
      ActivityLog.record!(project: Project.find(id), kind: "campo", what: "project.prioritization", from:, to:)
    end

    def board_shape
      stages = Array(board["stages"])
      errors.add(:board, :invalid) if stages.size > 5 || stages.any? { |s| !s.is_a?(Hash) || (s["color"].present? && !STAGE_COLORS.include?(s["color"])) || s["name"].to_s.size > 40 }
      errors.add(:board, :invalid) if (Array(board["list_columns"]) - LIST_COLUMNS).any?
      { "column_names" => LIST_COLUMNS, "ice_names" => ICE_KEYS }.each do |key, allowed|
        names = board[key]
        errors.add(:board, :invalid) if names && (!names.is_a?(Hash) || (names.keys - allowed).any? || names.values.any? { |n| n.to_s.size > 40 })
      end
    end
end
