class NotificationPreference < ApplicationRecord
  KINDS = %w[prazo falta resp etapa trava medicao mencao].freeze

  belongs_to :user
  validates :kind, inclusion: { in: KINDS }, uniqueness: { scope: :user_id }
end
