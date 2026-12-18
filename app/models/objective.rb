# Objetivo da empresa, ex.: "1.000 clientes pagantes até dez/2027". Mede-se pelas métricas
# de primeiro nível; as métricas filhas são as alavancas, movidas pelas iniciativas (cards).
class Objective < ApplicationRecord
  include Proposable
  include StrategyTracked

  STATUSES = %w[on_track at_risk off_track done].freeze
  TRACKED = %w[title pillar_id owner_id due_on status].freeze

  belongs_to :pillar, optional: true
  belongs_to :owner, class_name: "User", optional: true
  has_many :metrics, -> { order(:id) }, dependent: :destroy

  normalizes :title, with: ->(t) { t.squish }
  validates :title, presence: true, length: { maximum: 160 }
  validates :status, inclusion: { in: STATUSES }
  validate :owner_is_member

  before_create { self.position = (Objective.maximum(:position) || -1) + 1 }
  # Métrica com leituras não some junto com o objetivo: o histórico dos números fica.
  before_destroy :keep_readings, prepend: true

  def key_results = metrics.reject(&:lever?)
  def levers = metrics.select(&:lever?)
  # Alavancas que nenhuma iniciativa promete mover.
  def idle_levers = levers.select(&:without_initiative?)

  # Média do avanço das métricas principais (0 a 1); sem métrica, nil.
  def progress
    krs = key_results
    krs.sum(&:progress) / krs.size if krs.any?
  end

  private
    # Dono é alguém da empresa: membro aceito de algum projeto.
    def owner_is_member
      errors.add(:owner, :not_member) if owner_id_changed? && owner_id && !Membership.accepted.exists?(user_id: owner_id)
    end

    def keep_readings
      return unless MetricReading.where(metric_id: metrics.accepted.select(:id)).exists?
      errors.add(:base, :has_readings)
      throw :abort
    end
end
