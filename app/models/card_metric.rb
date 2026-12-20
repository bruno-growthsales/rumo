# Iniciativa (card de um projeto) que promete mover uma métrica.
class CardMetric < ApplicationRecord
  include Proposable
  include StrategyTracked
  TRACKED = [].freeze

  belongs_to :card
  belongs_to :metric

  validates :metric_id, uniqueness: { scope: :card_id }

  # O card é iniciativa de alguma métrica? Os marcos dele avisam as telas das metas.
  def self.linked?(card_id) = !!card_id && exists?(card_id:)

  def accept!
    transaction { super.tap { metric.accept! } }
  end

  def log_label = card.title
  def log_detail = metric.name
end
