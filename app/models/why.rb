# 5 Porquês: a cadeia de "por quê?" que leva à causa raiz do problema do card.
# De 1 a 5 por card, em ordem (position). Um pode ser marcado como causa raiz (root);
# sem marca, vale o último (Card#root_why). Cada mudança entra no histórico do card.
class Why < ApplicationRecord
  LIMIT = 5

  belongs_to :card, touch: true

  inertia_broadcasts_to ->(why) { why.card&.project }

  normalizes :body, with: ->(v) { v.to_s.strip }

  validates :body, presence: true, length: { maximum: 280 }
  validate :within_limit, on: :create

  # Número que a pessoa vê (1 a 5).
  def number = position + 1

  # Novo texto, com o de antes e o de agora no histórico.
  def change!(body)
    transaction do
      before = self.body
      update!(body:)
      card.log!(kind: "acao", what: "why.changed", from: before, to: self.body) if before != self.body
    end
    self
  end

  # Sai da cadeia; os de baixo sobem uma posição.
  def remove!
    transaction do
      destroy!
      card.whys.where("position > ?", position).update_all("position = position - 1")
      card.log!(kind: "acao", what: "why.removed", from: number, to: body)
    end
    card.whys.reset
  end

  # Marca (ou desmarca) como causa raiz. Só um por card; o histórico guarda a causa
  # que valia antes e a que vale agora (sem marca, a do último porquê).
  def mark_root!(on = true)
    card.transaction do
      before = card.root_cause.to_s
      card.whys.where.not(id:).where(root: true).update_all(root: false, updated_at: Time.current) if on
      update!(root: on)
      card.whys.reset
      after = card.root_cause.to_s
      card.log!(kind: "meta", what: "field.root_cause", from: before, to: after) if before != after
    end
    self
  end

  def to_h = { id:, position:, number:, body:, root: }

  private
    def within_limit
      errors.add(:base, :limit, count: LIMIT) if card_id && Why.where(card_id:).count >= LIMIT
    end
end
