# Resumo semanal de uma pessoa: o que fez nos últimos 7 dias, o que está em andamento e o
# que está atrasado, parado ou em risco nos projetos dela, e as metas da empresa que ela
# pode ver (progresso, ritmo necessário x atual, projeção). O e-mail de segunda
# (WeeklyDigestMailer) e o MCP (get_weekly_digest) usam o mesmo conteúdo.
class WeeklyDigest
  DAYS = 7

  attr_reader :user, :today

  # Segunda da semana de uma data: a chave do envio (users.weekly_digest_on).
  def self.week_of(date) = date.beginning_of_week(:monday)

  # projects: só parte dos projetos da pessoa (o MCP, quando outra pessoa pede, usa os em comum).
  def initialize(user, today: Date.current, base_url: nil, projects: nil)
    @user = user
    @today = today
    @base_url = base_url
    @projects = projects
  end

  def week = self.class.week_of(today)
  def since = today - DAYS

  # Nada a contar: nenhum trabalho da pessoa na semana e nenhuma meta que andou.
  def empty? = work_empty? && goals.none? { it[:moved] }

  def to_h
    {
      user: { id: user.id, name: user.name }, week: week.iso8601, since: since.iso8601, until: today.iso8601,
      url: @base_url, done:, status_updates: summary[:status_updates].map { with_url(it) }, doing: summary[:doing].map { with_url(it) },
      at_risk: summary[:at_risk].map { with_url(it) }, load: summary[:load], goals:, empty: empty?
    }
  end

  # O que a pessoa concluiu, com o projeto de cada card.
  def done
    @done ||= begin
      cards = Card.where(id: summary[:done].filter_map { it[:task_id] }).includes(:project).index_by(&:id)
      summary[:done].map do |row|
        card = cards[row[:task_id]]
        with_url(row.merge(project_id: card&.project_id, project: card&.project&.name))
      end
    end
  end

  def doing = summary[:doing]
  def at_risk = summary[:at_risk]
  def status_updates = summary[:status_updates]

  # Metas que a pessoa pode ver (quem é membro de algum projeto), sem propostas da IA nem
  # objetivos concluídos. "moved": alguma métrica ganhou leitura na semana.
  def goals
    @goals ||= if StrategyPermission.new(user).can_read?
      Objective.accepted.where.not(status: "done").includes(:owner, metrics: :readings).order(:position, :id).filter_map { goal(it) }
    else
      []
    end
  end

  private
    def projects = @projects || user.projects
    def summary = @summary ||= TeamStatus.new(projects, today:).summary(user, period: "week")
    def work_empty? = %i[done status_updates doing at_risk].all? { summary[it].empty? }

    def with_url(row)
      id = row[:task_id] || row[:id]
      pid = row[:project_id]
      @base_url && id && pid ? row.merge(url: "#{@base_url}/projects/#{pid}?card=#{id}") : row
    end

    def goal(objective)
      metrics = objective.metrics.reject { it.proposed? || it.lever? }
      return if metrics.empty?
      {
        id: objective.id, title: objective.title, status: objective.status, due_on: objective.due_on&.iso8601, owner: objective.owner&.name,
        progress: (metrics.sum(&:progress) / metrics.size).round(4),
        moved: metrics.any? { |m| m.readings.any? { it.created_at >= since.beginning_of_day } },
        url: @base_url && "#{@base_url}/metas/#{objective.id}",
        metrics: metrics.map { it.stats(today).slice(:id, :name, :unit, :direction, :start_value, :target_value, :current_value, :due_on, :last_read_on, :progress, :reached, :required_pace, :current_pace, :projection, :on_pace) }
      }
    end
end
