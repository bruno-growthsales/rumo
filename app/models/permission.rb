# O que cada tipo de cadastro pode fazer num projeto.
class Permission
  attr_reader :user, :project, :role

  # Projetos em que a pessoa pode criar cards (a mesma regra de can_create?).
  def self.creatable_projects(user) = user.projects.where.not(memberships: { role: "leitor" })
  # Projetos que a pessoa administra (a engrenagem das Configurações só aparece neles).
  def self.admin_project_ids(user) = user.projects.where(memberships: { role: "admin" }).pluck(:id)

  # role: o papel já lido junto com o projeto (lista de projetos sem consulta por projeto).
  def initialize(user, project, role: nil)
    @user = user
    @project = project
    @role = role || (user && project ? project.memberships.find_by(user: user)&.role : nil)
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
  # Cronômetro e horas no card: quem participa do projeto (leitor só acompanha).
  def can_track?(_card = nil) = can_create?
  # Registro de tempo só muda nas mãos de quem o lançou.
  def can_edit_time?(entry) = member? && entry.user_id == user.id
  # Acesso na hora com senha provisória: só admin do projeto que recebeu essa permissão.
  def can_instant_invite? = admin? && user.instant_invite?

  # IA: quem participa (leitor nunca), com a IA ligada no projeto e uma chave na instância.
  def can_use_ai? = member? && !viewer? && project.ai_enabled? && Ai.available?

  # Colaborador mexe nas ideias e nos cards que criou ou em que é responsável, em qualquer etapa.
  def can_edit?(card)
    return true if manager?
    role == "colaborador" && (card.idea? || card.participant?(user))
  end

  # Caixinha da subtarefa: quem edita a subtarefa ou o card de cima.
  def can_check?(card) = can_edit?(card) || (!!card.parent && can_edit?(card.parent))

  def to_h
    { role:, admin: admin?, manager: manager?, canCreate: can_create?, canMove: can_move?, canCancel: can_cancel?, aiEnabled: can_use_ai? }
  end
end
