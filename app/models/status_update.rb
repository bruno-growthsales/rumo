# Atualização curta de status de um card: a saúde (chave) e uma nota de quem acompanha.
# Só acrescenta: não se edita nem se apaga (sai junto só quando o card é apagado, no banco).
class StatusUpdate < ApplicationRecord
  HEALTHS = %w[on_track at_risk off_track].freeze
  # Saúdes que pedem atenção no resumo da equipe.
  RISKY = %w[at_risk off_track].freeze
  NOTE_MAX = 280

  belongs_to :card
  belongs_to :user, optional: true

  inertia_broadcasts_to ->(s) { s.card.project }
  inertia_broadcasts_to ->(s) { Strategy::STREAM if CardMetric.linked?(s.card_id) }

  normalizes :note, with: ->(v) { v.strip.presence }

  validates :health, inclusion: { in: HEALTHS }
  validates :note, length: { maximum: NOTE_MAX }
  validates :author_name, presence: true

  before_destroy { raise ActiveRecord::ReadOnlyRecord, "Atualizações de status não podem ser apagadas" }

  def readonly? = persisted?

  # A mais recente de cada card ({card_id => StatusUpdate}).
  def self.latest_by_card(card_ids)
    return {} if card_ids.empty?
    where(card_id: card_ids).select("DISTINCT ON (card_id) *").order(:card_id, created_at: :desc, id: :desc).index_by(&:card_id)
  end

  # Registra a atualização, entra no histórico (chave da saúde, nota como digitada)
  # e responde os pedidos de atualização em aberto do card.
  def self.post!(card:, user:, health:, note: nil)
    transaction do
      update = create!(card:, user:, author_name: user.name, health: health.to_s, note:)
      card.log!(kind: "nota", what: "status.#{update.health}", to: update.note)
      StatusRequest.answer!(card)
      update
    end
  end

  def to_h = { id:, health:, note:, at: created_at.iso8601, userId: user_id, userName: author_name }
end
