class Membership < ApplicationRecord
  ROLES = %w[admin gestor colaborador leitor].freeze

  belongs_to :project
  belongs_to :user
  belongs_to :area, optional: true

  validates :role, inclusion: { in: ROLES }
  validates :user_id, uniqueness: { scope: :project_id }
  validate :keeps_one_admin, on: :update

  def admin? = role == "admin"

  private
    def keeps_one_admin
      return unless role_changed?(from: "admin")
      errors.add(:role, :last_admin) unless project.memberships.where(role: "admin").where.not(id: id).exists?
    end
end
