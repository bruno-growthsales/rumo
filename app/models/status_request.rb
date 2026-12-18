# Pedido automático de atualização: card em Executando parado há dias pede uma palavra
# do responsável. Vira aviso (Notifications, tipo "status") até alguém postar um status.
class StatusRequest < ApplicationRecord
  belongs_to :card
  belongs_to :user

  scope :open, -> { where(answered_at: nil) }

  # Responde os pedidos em aberto do card (qualquer status postado vale).
  def self.answer!(card, now: Time.current) = open.where(card:).update_all(answered_at: now, updated_at: now)

  # Job diário: pede atualização em cada card parado e fecha os pedidos de cards que
  # saíram de Executando. Não duplica pedido em aberto; respeita a preferência de aviso.
  # Devolve quantos pedidos novos foram criados.
  def self.ask_stale!(now: Time.current)
    open.joins(:card).where.not(cards: { stage: Card.stages[:executing] }).update_all(answered_at: now, updated_at: now)
    created = 0
    Project.find_each do |project|
      cards = project.cards.executing.includes(:owner, solutions: [ :assignees, { steps: :assignees } ]).to_a
      idle = TeamStatus.last_activity(cards.map(&:id))
      limit = now - project.status_stale_days.days
      cards.each do |card|
        next if (idle[card.id] || card.updated_at) > limit
        TeamStatus.responsible(card).each do |user|
          next unless user.preference("status").bell
          next if open.exists?(card:, user:)
          create!(card:, user:)
          created += 1
        end
      end
    end
    created
  end
end
