# Jornada de um objetivo numa linha do tempo: o histórico das metas (StrategyLog), as leituras
# das métricas e os marcos dos cards ligados como iniciativa (criação, entrada em Executando,
# finalização e status de saúde), tirados do ActivityLog e do StatusUpdate.
# Visibilidade: proposta só para quem edita as metas; card de projeto que a pessoa não acessa
# entra só como contagem por dia e marco, sem título nem nota. Só leitura, valores neutros.
class ObjectiveJourney
  LIMIT = 300
  # Etapas que viram marco no histórico do card (número da etapa => marco).
  STAGES = { "2" => "executing", "4" => "finished" }.freeze

  def initialize(objective, user, permission: StrategyPermission.new(user), base_url: nil)
    @objective = objective
    @user = user
    @permission = permission
    @base_url = base_url
  end

  def to_h
    list = (logs + readings + milestones + statuses).sort_by { [ it[:on], it[:at].to_s ] }.reverse
    hidden = hidden_events
    {
      objective: { id: @objective.id, title: @objective.title },
      events: list.first(LIMIT),
      # Marcos de cards que a pessoa não acessa: só quantos, por dia e marco.
      hidden: hidden,
      hidden_count: hidden.sum { it[:count] }
    }
  end

  private
    def editor? = @permission.can_edit?
    def metrics = @metrics ||= @objective.metrics.to_a.select { editor? || !it.proposed? }
    def links = @links ||= CardMetric.where(metric_id: metrics.map(&:id)).includes(:metric, card: :project).to_a.select { editor? || !it.proposed? }
    def project_ids = @project_ids ||= @user.projects.pluck(:id).to_set
    def cards = @cards ||= links.map(&:card).uniq
    def visible_cards = @visible_cards ||= cards.select { project_ids.include?(it.project_id) }.index_by(&:id)
    def hidden_ids = @hidden_ids ||= cards.map(&:id) - visible_cards.keys

    # Leitura tem evento próprio (com valor e unidade); o registro dela no histórico ficaria repetido.
    def logs
      StrategyLog.visible_to(@permission).where(objective_id: @objective.id).where.not(what: "reading.recorded").reorder(seq: :desc).limit(LIMIT).map do |l|
        { type: "log", on: l.created_at.to_date.iso8601, at: l.created_at.iso8601, what: l.what, label: l.label, from: l.from_value, to: l.to_value, by: l.actor_name, via: l.via }
      end
    end

    def readings
      by_id = metrics.index_by(&:id)
      MetricReading.where(metric_id: by_id.keys).order(read_on: :desc, id: :desc).limit(LIMIT).map do |r|
        m = by_id[r.metric_id]
        { type: "reading", on: r.read_on.iso8601, at: r.created_at.iso8601, metric: { id: m.id, name: m.name, unit: m.unit }, value: r.value.to_f, by: r.author_name, via: r.via }
      end
    end

    def milestones = card_logs(visible_cards.keys).map { |l| card_event(visible_cards[l.card_id], milestone(l), l.created_at, by: l.actor_name, via: l.via) }

    def statuses
      StatusUpdate.where(card_id: visible_cards.keys).order(created_at: :desc).limit(LIMIT).map do |s|
        card_event(visible_cards[s.card_id], "status", s.created_at, by: s.author_name, health: s.health, note: s.note)
      end
    end

    def hidden_events
      events = card_logs(hidden_ids).map { [ it.created_at.to_date.iso8601, milestone(it) ] }
      events += StatusUpdate.where(card_id: hidden_ids).pluck(:created_at).map { [ it.to_date.iso8601, "status" ] }
      events.tally.map { |(on, kind), count| { on:, milestone: kind, count: } }.sort_by { [ it[:on], it[:milestone] ] }.reverse
    end

    # Criação e entrada em Executando ou Finalizado, na ordem do histórico.
    def card_logs(ids)
      return [] if ids.empty?
      ActivityLog.where(card_id: ids).where("what = 'created' OR (what = 'stage' AND to_value IN (?))", STAGES.keys).reorder(created_at: :desc, id: :desc).limit(LIMIT)
    end

    def milestone(log) = log.what == "created" ? "created" : STAGES.fetch(log.to_value)

    def card_event(card, kind, time, **extra)
      {
        type: "card", milestone: kind, on: time.to_date.iso8601, at: time.iso8601,
        card: { id: card.id, title: card.title, project_id: card.project_id, project_name: card.project.name, url: @base_url && "#{@base_url}/projects/#{card.project_id}?card=#{card.id}" },
        metrics: links.select { it.card_id == card.id }.map { it.metric.name }
      }.merge(extra)
    end
end
