# Metas da empresa vistas e mudadas em nome de uma pessoa: usado pela tela (/metas), pelo MCP
# e pela API de leituras. As regras de acesso passam por StrategyPermission; as mudanças
# usam os métodos dos modelos, então entram no histórico da empresa e no tempo real.
class StrategyApi
  Error = TaskApi::Error
  Denied = TaskApi::Denied
  class NotFound < Error; end

  OBJECTIVE_FIELDS = %w[title pillar_id owner_id due_on status].freeze
  METRIC_FIELDS = %w[name unit start_value target_value start_on due_on direction parent_id].freeze

  attr_reader :user, :today, :permission

  def initialize(user, base_url: nil, today: Date.current)
    @user = user
    @base_url = base_url
    @today = today
    @permission = StrategyPermission.new(user)
  end

  # Consultas

  # Pilares com seus objetivos, os sem pilar e os lotes ainda propostos.
  def overview
    read!
    objectives = visible(Objective.includes(:pillar, :owner, metrics: %i[readings card_metrics])).order(:position, :id).to_a
    {
      can_edit: permission.can_edit?,
      pillars: Pillar.order(:position, :id).map { |p| { id: p.id, name: p.name, objectives: objectives.select { it.pillar_id == p.id }.map { brief(it) } } },
      without_pillar: objectives.select { it.pillar_id.nil? }.map { brief(it) },
      pending_batches: permission.can_edit? ? Strategy.pending_batches : []
    }
  end

  # Painel completo de um objetivo.
  def objective(id)
    o = find_objective(id, includes: { metrics: [ :readings, { card_metrics: { card: :project } } ] })
    metrics = visible_metrics(o)
    brief(o, metrics).merge(
      metrics: metrics.map { |m| metric_panel(m) },
      idle_levers: metrics.select { |m| m.lever? && m.card_metrics.none? { visible_link?(it) } }.map { |m| { id: m.id, name: m.name } },
      history: StrategyLog.visible_to(permission).where(objective_id: o.id).reorder(seq: :desc).limit(40).map(&:to_h)
    )
  end

  # Linha do tempo do objetivo: histórico, leituras e marcos das iniciativas (ObjectiveJourney).
  def journey(id) = ObjectiveJourney.new(find_objective(id), user, permission:, base_url: @base_url).to_h

  # Pessoas que podem ser donas de objetivo: quem é membro de algum projeto.
  def people = User.where(id: Membership.accepted.select(:user_id)).order(:name).map { |u| { id: u.id, name: u.name } }

  # Ações

  def create_objective(title:, pillar_id: nil, pillar: nil, owner_id: nil, due_on: nil, status: nil, proposed: false, batch_id: nil)
    edit!
    o = Objective.create!(title:, pillar: Pillar.resolve(id: pillar_id, name: pillar), owner_id:, due_on:, status: status.presence || "on_track", proposed: !!proposed, batch_id:)
    objective(o.id)
  rescue ActiveRecord::RecordNotFound
    raise NotFound, "pillar #{pillar_id} not found"
  end

  def update_objective(id:, **fields)
    edit!
    o = find_objective(id)
    attrs = fields.stringify_keys.slice(*OBJECTIVE_FIELDS)
    raise Error, "nothing to update (fields: #{OBJECTIVE_FIELDS.join(', ')})" if attrs.empty?
    o.update!(attrs)
    objective(o.id)
  end

  def create_metric(name:, target_value:, objective_id: nil, parent_id: nil, unit: nil, start_value: 0, start_on: nil, due_on: nil, direction: "up", proposed: false, batch_id: nil)
    edit!
    objective = objective_id.presence && find_objective(objective_id)
    parent = parent_id.presence && find_metric(parent_id)
    raise Error, "give objective_id or parent_id" unless objective || parent
    m = Metric.create!(name:, target_value:, objective:, parent:, unit:, start_value: start_value || 0, start_on:, due_on: due_on.presence || objective&.due_on,
                       direction: direction.presence || "up", proposed: !!proposed, batch_id:)
    metric_panel(m)
  end

  def update_metric(id:, **fields)
    edit!
    m = find_metric(id)
    attrs = fields.stringify_keys.slice(*METRIC_FIELDS)
    raise Error, "nothing to update (fields: #{METRIC_FIELDS.join(', ')})" if attrs.empty?
    m.update!(attrs)
    metric_panel(m.reload)
  end

  # Leitura por id ou pelo nome exato da métrica (sem diferenciar maiúsculas).
  def record_metric(value:, date: nil, metric_id: nil, metric_name: nil)
    m = metric_id.present? ? find_metric(metric_id) : metric_named(metric_name)
    deny! unless permission.can_record?(m)
    reading = m.record!(value:, on: parse_date(date), author: user)
    { reading: reading.to_h, metric: m.reload.stats(today) }
  end

  # Métricas aceitas para escolher no card ("Métrica que move"), com o objetivo de cada uma.
  def metric_choices
    read!
    Metric.accepted.includes(:objective, :readings).order(:name).map { |m| { id: m.id, name: m.name, unit: m.unit, objective: m.objective&.title, target: m.target_value.to_f, current: m.current_value.to_f } }
  end

  # Card de um projeto da pessoa passa a prometer mover a métrica. Quem edita as metas
  # liga qualquer card; quem edita o card liga uma métrica aceita (e entra no histórico dele).
  def link_initiative(card_id:, metric_id:, proposed: false, batch_id: nil)
    card = Card.where(project: user.projects).find_by(id: card_id) || raise(NotFound, "task #{card_id} not found")
    from_card = !permission.can_edit?
    card_edit!(card) if from_card
    metric = find_metric(metric_id)
    raise NotFound, "metric #{metric_id} not found" if from_card && metric.proposed?
    # Proposta (lote da IA) é coisa de quem edita as metas.
    proposed = false if from_card
    link = CardMetric.find_by(card:, metric:)
    link ||= ApplicationRecord.transaction do
      CardMetric.create!(card:, metric:, proposed: !!proposed, batch_id:).tap { card.log!(kind: "meta", what: "metric.linked", to: metric.name) unless proposed }
    end
    initiative(link)
  end

  def unlink_initiative(id:)
    link = CardMetric.find_by(id:) || raise(NotFound, "link #{id} not found")
    raise NotFound, "link #{id} not found" unless visible_link?(link)
    card_edit!(link.card) unless permission.can_edit?
    ApplicationRecord.transaction do
      link.destroy!
      link.card.log!(kind: "meta", what: "metric.unlinked", to: link.metric.name) unless link.proposed?
    end
    { removed: id }
  end

  # Aceita um lote inteiro ou itens soltos.
  def accept_proposed(batch_id: nil, objective_ids: [], metric_ids: [], link_ids: [])
    edit!
    ApplicationRecord.transaction do
      count = batch_id.present? ? Strategy.accept_batch!(batch_id) : 0
      count += proposals(objective_ids:, metric_ids:, link_ids:).each(&:accept!).size
      { accepted: count }
    end
  end

  # Descarta itens soltos ainda propostos.
  def discard_proposed(objective_ids: [], metric_ids: [], link_ids: [])
    edit!
    ApplicationRecord.transaction { { removed: proposals(objective_ids:, metric_ids:, link_ids:).each(&:discard!).size } }
  end

  def undo_batch(batch_id:)
    edit!
    raise Error, "batch_id is required" if batch_id.blank?
    { removed: Strategy.undo_batch!(batch_id) }
  end

  private
    def read! = permission.can_read? || deny!
    def edit! = permission.can_edit? || deny!
    def card_edit!(card) = (permission.can_read? && Permission.new(user, card.project).can_edit?(card)) || deny!
    def deny! = raise(Denied, I18n.t("flash.denied"))

    # Proposta só aparece para quem edita (é quem decide aceitar ou não).
    def visible(scope) = permission.can_edit? ? scope : scope.accepted

    def find_objective(id, includes: [])
      read!
      visible(Objective).includes(includes).find_by(id:) || raise(NotFound, "objective #{id} not found")
    end

    def find_metric(id)
      read!
      visible(Metric).find_by(id:) || raise(NotFound, "metric #{id} not found")
    end

    def metric_named(name)
      read!
      found = visible(Metric).where("LOWER(name) = ?", name.to_s.squish.downcase).to_a
      raise NotFound, "metric #{name.inspect} not found" if found.empty?
      raise Error, "more than one metric named #{name.inspect}: use metric_id (#{found.map(&:id).join(', ')})" if found.size > 1
      found.first
    end

    def proposals(objective_ids:, metric_ids:, link_ids:)
      Objective.proposed.where(id: Array(objective_ids)).to_a + Metric.proposed.where(id: Array(metric_ids)).to_a + CardMetric.proposed.where(id: Array(link_ids)).to_a
    end

    def parse_date(date)
      date.presence && Date.iso8601(date.to_s)
    rescue Date::Error
      raise Error, "date must be YYYY-MM-DD"
    end

    def visible_metrics(o) = o.metrics.to_a.select { permission.can_edit? || !it.proposed? }

    def brief(o, metrics = visible_metrics(o))
      main = metrics.reject(&:lever?)
      {
        id: o.id, title: o.title, pillar: o.pillar && { id: o.pillar_id, name: o.pillar.name },
        owner: o.owner && { id: o.owner_id, name: o.owner.name }, due_on: o.due_on&.iso8601, status: o.status,
        proposed: o.proposed, batch_id: o.batch_id,
        progress: main.any? ? (main.sum(&:progress) / main.size).round(4) : nil,
        key_results: main.map { |m| m.stats(today) }
      }
    end

    def metric_panel(m)
      links = m.card_metrics.select { visible_link?(it) }
      m.stats(today).merge(
        series: m.series.map { |d, v| { date: d.iso8601, value: v.to_f } },
        initiatives: links.map { initiative(it) },
        hidden_initiatives: m.card_metrics.size - links.size
      )
    end

    # Card de projeto em que a pessoa não está não aparece (só conta).
    def visible_link?(link) = (permission.can_edit? || !link.proposed?) && project_ids.include?(link.card.project_id)
    def project_ids = @project_ids ||= user.projects.pluck(:id).to_set

    def initiative(link)
      c = link.card
      {
        link_id: link.id, card_id: c.id, title: c.title, project: { id: c.project_id, name: c.project.name },
        stage: c.stage_number, stage_name: c.project.stage_name(c.stage_number), proposed: link.proposed, batch_id: link.batch_id,
        url: @base_url && "#{@base_url}/projects/#{c.project_id}?card=#{c.id}"
      }
    end
end
