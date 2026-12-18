# Quem está fazendo o quê, por pessoa: em andamento (cards em Executando), atrasados,
# parados há dias, saúde mais recente e carga (cards abertos em que responde).
# A aba Equipe faz a mesma conta no cliente (views/team.tsx), com os dados do quadro e
# os filtros da tela; o MCP (team_status) e o resumo por pessoa usam esta.
class TeamStatus
  # Período do resumo: desde ontem ou nos últimos 7 dias.
  PERIODS = { "yesterday" => 1, "week" => 7 }.freeze
  # O que conta como "feito" no histórico: soluções e passos concluídos (registros antigos),
  # card ou subtarefa que avançou para Em medição ou Finalizado.
  DONE = %w[solution.done.on step.done.on].freeze

  # Última atividade de cada card ({card_id => hora}): histórico (inclui status) e comentários.
  def self.last_activity(card_ids)
    return {} if card_ids.empty?
    logs = ActivityLog.where(card_id: card_ids).group(:card_id).maximum(:created_at)
    comments = Comment.where(card_id: card_ids).group(:card_id).maximum(:created_at)
    logs.merge(comments) { |_, a, b| [ a, b ].max }
  end

  # Quem responde pelo card: o responsável; sem ele, quem responde pelas subtarefas abertas.
  def self.responsible(card)
    return [ card.owner ] if card.owner
    card.open_children.filter_map(&:owner).uniq
  end

  # Responsável pelo card ou por uma subtarefa aberta dele.
  def self.involved?(card, user) = card.owner_id == user.id || card.open_children.any? { it.owner_id == user.id }

  attr_reader :today

  def initialize(projects, today: Date.current, area_id: nil)
    @projects = projects
    @today = today
    scope = Card.open.where(project: projects).includes(:project, :owner, children: [ :owner, :children ])
    scope = scope.where(area_id:) if area_id.present?
    # Subtarefa cujo card de cima também está aberto conta por ele (não duas vezes).
    @cards = scope.order(:project_id, :position, :id).to_a
    ids = @cards.to_set(&:id)
    @cards.reject! { ids.include?(it.parent_id) }
    @idle = self.class.last_activity(@cards.map(&:id))
    @latest = StatusUpdate.latest_by_card(@cards.map(&:id))
  end

  def members = User.where(id: Membership.accepted.where(project: @projects).select(:user_id)).order(:name)

  # Uma linha por pessoa (ou só a pedida).
  def people(user_id: nil)
    list = members
    list = list.where(id: user_id) if user_id
    list.map { |u| person(u) }
  end

  def person(user)
    mine = @cards.select { |c| self.class.involved?(c, user) }
    doing = mine.select(&:executing?)
    health = mine.filter_map { @latest[it.id] }.max_by(&:created_at)
    {
      user: { id: user.id, name: user.name },
      load: mine.size,
      doing: doing.map { item(it, user) },
      late: mine.select { late?(it, user) }.map { item(it, user) },
      stale: doing.select { stale?(it) }.map { item(it, user) },
      health: health && { health: health.health, note: health.note, at: health.created_at.iso8601, task_id: health.card_id }
    }
  end

  # Resumo de uma pessoa no período: o que fez, o que está em andamento e o que está em risco.
  def summary(user, period: "week")
    days = PERIODS.fetch(period.to_s) { raise ArgumentError, "period must be one of #{PERIODS.keys.join(', ')}" }
    since = (today - days).beginning_of_day
    row = person(user)
    done = ActivityLog.where(project: @projects, actor: user, created_at: since..).where("what IN (?) OR (what = 'stage' AND to_value IN ('3', '4'))", DONE)
                      .includes(:card).order(:created_at).map { |l| { at: l.created_at.iso8601, what: l.what, title: l.what == "stage" ? l.card&.title : l.to_value, stage: l.what == "stage" ? l.to_value.to_i : nil, task_id: l.card_id } }
    updates = StatusUpdate.joins(:card).where(cards: { project_id: @projects }, user:, created_at: since..).includes(:card).order(:created_at)
                          .map { |s| s.to_h.slice(:health, :note, :at).merge(task_id: s.card_id, task: s.card.title) }
    risky = (row[:late] + row[:stale] + row[:doing].select { StatusUpdate::RISKY.include?(it[:health]) }).uniq { it[:id] }
    { user: row[:user], period: period.to_s, since: since.to_date.iso8601, done:, status_updates: updates, doing: row[:doing], at_risk: risky.map { it.merge(reasons: reasons(it)) }, load: row[:load] }
  end

  private
    def late?(card, user) = (due = due_for(card, user)).present? && due < today
    def stale?(card) = idle_days(card) >= card.project.status_stale_days
    def idle_days(card) = (today - (@idle[card.id] || card.updated_at).to_date).to_i

    # Prazo do card para quem é responsável; para quem está só numa subtarefa, o dela.
    def due_for(card, user)
      return card.due_on if card.owner_id == user.id
      mine(card, user).filter_map(&:due_on).min
    end

    def mine(card, user) = card.open_children.select { it.owner_id == user.id }

    def item(card, user)
      latest = @latest[card.id]
      {
        id: card.id, project_id: card.project_id, project: card.project.name, title: card.title, stage: card.stage_number,
        due: due_for(card, user)&.iso8601, idle_days: idle_days(card), stale_after: card.project.status_stale_days,
        health: latest&.health, note: latest&.note,
        subtasks: mine(card, user).map(&:title)
      }
    end

    # Por que o card está em risco: atraso, parado, saúde marcada.
    def reasons(row)
      list = []
      list << "late" if row[:due] && row[:due] < today.iso8601
      list << "stale" if row[:stage] == 2 && row[:idle_days] >= row[:stale_after]
      list << row[:health] if StatusUpdate::RISKY.include?(row[:health])
      list
    end
end
