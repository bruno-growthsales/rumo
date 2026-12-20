# Acompanhamento da equipe pelo MCP: status por pessoa e atualização de status nos cards.
# Parte de user.projects e passa pela Permission, como o TaskApi.
class TeamApi
  attr_reader :user

  def initialize(user, today: Date.current, base_url: nil)
    @user = user
    @today = today
    @base_url = base_url
  end

  # Sem pessoa: uma linha por membro (em andamento, atrasados, parados, saúde, carga).
  # Com pessoa: o resumo dela no período (feito, em andamento, em risco).
  def team_status(project_id:, person_id: nil, period: "week", area_id: nil)
    project = user.projects.find_by(id: project_id) || raise(TaskApi::Error, "project #{project_id} not found")
    team = TeamStatus.new([ project ], today: @today, area_id:)
    base = { project: { id: project.id, name: project.name, stale_after_days: project.status_stale_days }, today: @today.iso8601 }
    return base.merge(people: team.people) if person_id.blank?
    person = team.members.find_by(id: person_id) || raise(TaskApi::Error, "person #{person_id} is not a member of project #{project.id}")
    base.merge(team.summary(person, period:))
  rescue ArgumentError => e
    raise TaskApi::Error, e.message
  end

  # Resumo semanal (o mesmo do e-mail de segunda). Sem pessoa, o de quem chama; de outra
  # pessoa, só com os projetos em comum, como o team_status mostra.
  def weekly_digest(person_id: nil)
    return WeeklyDigest.new(user, today: @today, base_url: @base_url).to_h if person_id.blank? || person_id.to_i == user.id
    shared = user.projects.select(:id)
    person = User.joins(:memberships).where(memberships: { project_id: shared }).distinct.find_by(id: person_id) || raise(TaskApi::Error, "person #{person_id} is not a member of your projects")
    WeeklyDigest.new(person, today: @today, base_url: @base_url, projects: person.projects.where(id: shared)).to_h
  end

  def post_status_update(task_id:, health:, note: nil)
    card = Card.where(project: user.projects).find_by(id: task_id) || raise(TaskApi::Error, "task #{task_id} not found")
    raise TaskApi::Denied, I18n.t("flash.denied") unless Permission.new(user, card.project).can_edit?(card)
    raise TaskApi::Error, "health must be one of #{StatusUpdate::HEALTHS.join(', ')}" unless StatusUpdate::HEALTHS.include?(health.to_s)
    update = StatusUpdate.post!(card:, user:, health:, note:)
    { task_id: card.id, title: card.title, status: update.to_h.slice(:health, :note, :at, :userName) }
  end
end
