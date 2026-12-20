class NotificationPreference < ApplicationRecord
  KINDS = %w[prazo falta resp etapa trava medicao mencao status weekly_digest].freeze
  # Tipos que só existem por e-mail (sem aviso no sino).
  MAIL_ONLY = %w[weekly_digest].freeze
  # Ligados no e-mail sem a pessoa pedir.
  MAIL_BY_DEFAULT = %w[prazo weekly_digest].freeze

  belongs_to :user
  validates :kind, inclusion: { in: KINDS }, uniqueness: { scope: :user_id }

  # Como fica o tipo enquanto a pessoa não mexeu nele.
  def self.defaults(kind) = { bell: MAIL_ONLY.exclude?(kind.to_s), mail: MAIL_BY_DEFAULT.include?(kind.to_s) }
end
