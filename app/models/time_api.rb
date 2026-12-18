# Tempo visto e mudado em nome de uma pessoa (MCP): cronômetro e o relatório tirado do
# histórico. Tudo parte de user.projects e passa pela Permission, como no TaskApi.
class TimeApi
  Error = TaskApi::Error
  Denied = TaskApi::Denied

  attr_reader :user

  def initialize(user, today: Date.current)
    @user = user
    @today = today
  end

  # Liga o cronômetro na tarefa; o que estiver aberto (em qualquer tarefa) fecha.
  def start_timer(task_id:, note: nil)
    card = Card.where(project: user.projects).find_by(id: task_id) || raise(Error, "task #{task_id} not found")
    raise Denied, I18n.t("flash.denied") unless Permission.new(user, card.project).can_track?(card)
    stopped = user.time_entries.running.first
    entry = TimeEntry.start!(user:, card:, note:)
    { running: entry_info(entry), stopped: stopped && entry_info(stopped.reload) }
  end

  def stop_timer
    entry = user.time_entries.running.first || raise(Error, "no timer running")
    entry.stop!
    { stopped: entry_info(entry) }
  end

  # Período em datas ISO (padrão: últimos 90 dias); person_id restringe aos cards da pessoa.
  def report(project_ids: nil, from: nil, to: nil, person_id: nil, stale_days: nil)
    ids = Array(project_ids).compact_blank.map(&:to_i)
    projects = ids.any? ? user.projects.where(id: ids).to_a : user.projects.to_a
    raise Error, "project not found" if ids.any? && projects.empty?
    report = TimeReport.new(projects, from: date(from), to: date(to), person_id:, stale_days:)
    report.summary.merge(projects: projects.map { |p| { id: p.id, name: p.name } }, running_timer: user.time_entries.running.first&.then { entry_info(it) })
  end

  private
    def date(value)
      value.presence && Date.iso8601(value.to_s)
    rescue Date::Error
      raise Error, "dates must be YYYY-MM-DD"
    end

    def entry_info(e)
      { id: e.id, task_id: e.card_id, task: e.card.title, started_at: e.started_at.iso8601, ended_at: e.ended_at&.iso8601, hours: (e.seconds / 3600.0).round(2), note: e.note, via: e.via }
    end
end
