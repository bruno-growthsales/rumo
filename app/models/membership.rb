class Membership < ApplicationRecord
  ROLES = {
    "admin" => [ "Administrador", "Faz tudo, inclusive usuários, áreas, quadro e projetos." ],
    "gestor" => [ "Gestor", "Cria, planeja, muda de etapa e mede qualquer card." ],
    "colaborador" => [ "Colaborador", "Cria ideias e atualiza os cards em que é responsável. Não muda de etapa." ],
    "leitor" => [ "Leitor", "Só acompanha." ]
  }.freeze

  belongs_to :project
  belongs_to :user
  belongs_to :area, optional: true

  validates :role, inclusion: { in: ROLES.keys }
  validates :user_id, uniqueness: { scope: :project_id }
  validate :keeps_one_admin, on: :update

  def admin? = role == "admin"

  private
    def keeps_one_admin
      return unless role_changed?(from: "admin")
      errors.add(:role, "precisa de pelo menos um administrador") unless project.memberships.where(role: "admin").where.not(id: id).exists?
    end
end
