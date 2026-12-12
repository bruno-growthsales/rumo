# Pessoa num projeto. Sem accepted_at é um convite pendente: não dá acesso a nada.
class Membership < ApplicationRecord
  ROLES = %w[admin gestor colaborador leitor].freeze

  belongs_to :project
  belongs_to :user
  belongs_to :area, optional: true
  belongs_to :invited_by, class_name: "User", optional: true

  # A lista de pessoas aparece no quadro (responsáveis, menções)
  inertia_broadcasts_to :project

  scope :accepted, -> { where.not(accepted_at: nil) }
  scope :pending, -> { where(accepted_at: nil) }

  validates :role, inclusion: { in: ROLES }
  # Vale para convites e membros: não se convida quem já está ou já foi convidado
  validates :user_id, uniqueness: { scope: :project_id }
  validate :keeps_one_admin, on: :update

  def admin? = role == "admin"
  def pending? = accepted_at.nil?
  def accept! = update!(accepted_at: Time.current)

  # Dá acesso na hora, sem e-mail: aceita o convite e, se a conta nunca foi usada, cria uma
  # senha provisória. Devolve a senha, ou nil quando a pessoa já tem a dela (não é trocada).
  # Com convite de outro projeto, não: quem recebesse a senha entraria lá como a pessoa.
  def activate!
    transaction do
      elsewhere = Membership.where(user_id:).where.not(project_id:).exists?
      password = user.activated? || elsewhere ? nil : user.reset_temporary_password!
      accept!
      password
    end
  end

  # Último administrador aceito não sai nem é removido: o projeto ficaria sem dono.
  def last_admin? = admin? && !pending? && !project.memberships.where(role: "admin").where.not(id: id).exists?

  private
    def keeps_one_admin
      return unless role_changed?(from: "admin") && !pending?
      errors.add(:role, :last_admin) unless project.memberships.where(role: "admin").where.not(id: id).exists?
    end
end
