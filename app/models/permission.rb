# O que cada tipo de cadastro pode fazer num projeto.
class Permission
  attr_reader :user, :project, :role

  # Projetos em que a pessoa pode criar cards (a mesma regra de can_create?).
  def self.creatable_projects(user) = user.projects.where.not(memberships: { role: "leitor" })

  def initialize(user, project)
    @user = user
    @project = project
    @role = user && project ? project.memberships.find_by(user: user)&.role : nil
  end

  def member? = role.present?
  def admin? = role == "admin"
  def manager? = admin? || role == "gestor"
  def viewer? = role == "leitor"

  def can_create? = member? && !viewer?
  def can_move?(_card = nil) = manager?
  def can_admin? = admin?
  # Acesso na hora com senha provisória: só admin do projeto que recebeu essa permissão.
  def can_instant_invite? = admin? && user.instant_invite?

  # Colaborador mexe nas ideias e nos cards em que é responsável.
  def can_edit?(card)
    return true if manager?
    role == "colaborador" && (card.idea? || card.participant?(user))
  end

  def to_h
    { role:, admin: admin?, manager: manager?, canCreate: can_create?, canMove: can_move? }
  end
end
