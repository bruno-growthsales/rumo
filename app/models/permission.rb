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
  # Quem participa do card também muda de etapa (as travas continuam valendo em Card#move_to!).
  def can_move?(card = nil)
    return true if manager?
    !!card && member? && !viewer? && card.participant?(user)
  end

  # Cancelar e reabrir continuam com gestor e administrador.
  def can_cancel?(_card = nil) = manager?
  def can_admin? = admin?
  def can_add_area? = manager?
  # Acesso na hora com senha provisória: só admin do projeto que recebeu essa permissão.
  def can_instant_invite? = admin? && user.instant_invite?

  # Colaborador mexe nas ideias e nos cards que criou ou em que é responsável, em qualquer etapa.
  def can_edit?(card)
    return true if manager?
    role == "colaborador" && (card.idea? || card.participant?(user))
  end

  def to_h
    { role:, admin: admin?, manager: manager?, canCreate: can_create?, canMove: can_move?, canCancel: can_cancel? }
  end
end
