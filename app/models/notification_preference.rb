class NotificationPreference < ApplicationRecord
  KINDS = %w[prazo falta resp etapa trava medicao mencao status].freeze

  belongs_to :user
  validates :kind, inclusion: { in: KINDS }, uniqueness: { scope: :user_id }
end
