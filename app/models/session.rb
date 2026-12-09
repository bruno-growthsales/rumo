class Session < ApplicationRecord
  TTL = 30.days
  REFRESH_AFTER = 1.day

  belongs_to :user

  # Sessão sem uso por 30 dias expira.
  scope :active, -> { where(updated_at: TTL.ago..) }
  scope :expired, -> { where(updated_at: ...TTL.ago) }

  # Renova no máximo uma vez por dia, pra não gravar a cada requisição.
  def stale? = updated_at < REFRESH_AFTER.ago
end
