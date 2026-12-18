# Número que diz se um objetivo anda. Métrica de primeiro nível mede o objetivo; métrica
# filha (parent) é uma alavanca dela. Leituras dão a série; cards ligados são as iniciativas.
class Metric < ApplicationRecord
  include Proposable
  include StrategyTracked

  DIRECTIONS = %w[up down].freeze
  TRACKED = %w[name unit start_value target_value start_on due_on direction parent_id objective_id].freeze
  # Ritmo atual: tendência das leituras das últimas semanas antes da mais recente.
  PACE_WINDOW = 56

  belongs_to :objective, optional: true
  belongs_to :parent, class_name: "Metric", optional: true
  has_many :children, -> { order(:id) }, class_name: "Metric", foreign_key: :parent_id, inverse_of: :parent, dependent: :nullify
  has_many :readings, -> { order(:read_on, :id) }, class_name: "MetricReading", inverse_of: :metric
  has_many :card_metrics, dependent: :destroy
  has_many :cards, through: :card_metrics

  normalizes :name, :unit, with: ->(v) { v.squish }
  validates :name, presence: true, length: { maximum: 120 }
  validates :unit, length: { maximum: 20 }
  validates :target_value, :start_value, numericality: true
  validates :direction, inclusion: { in: DIRECTIONS }
  validate :parent_in_same_tree

  # Alavanca segue o objetivo da métrica-mãe.
  before_validation { self.objective_id = parent.objective_id if parent }
  before_destroy :keep_readings, prepend: true

  def up? = direction == "up"

  # Aceitar uma métrica aceita também o que está acima dela: nada aceito fica pendurado numa proposta.
  def accept!
    transaction do
      super
      parent&.accept!
      objective&.accept!
    end
    self
  end
  def lever? = parent_id.present?
  def without_initiative? = card_metrics.empty?

  def record!(value:, on: nil, author: Current.user, via: Current.via)
    readings.create!(value:, read_on: on.presence || Date.current, author:, author_name: author&.name || "Rumo", via: via.presence)
  end

  # Uma leitura por data (a última lançada vale), em ordem.
  def series
    readings.to_a.group_by(&:read_on).map { |date, rs| [ date, rs.max_by(&:id).value ] }.sort_by(&:first)
  end

  def last_point = series.last
  def current_value = last_point&.last || start_value

  # Quanto falta, sempre positivo (zero quando chegou).
  def remaining = [ (target_value - current_value) * sign, 0 ].max
  def reached? = remaining.zero?

  # Avanço de 0 a 1 entre o valor de partida e o alvo.
  def progress
    span = (target_value - start_value) * sign
    return (reached? ? 1.0 : 0.0) unless span.positive?
    (((current_value - start_value) * sign) / span).clamp(0, 1).to_f.abs
  end

  # Quanto a métrica precisa andar por semana, daqui ao prazo (com sinal, na unidade dela).
  def required_pace(today = Date.current)
    return if reached? || due_on.nil? || due_on <= today
    ((target_value - current_value) / ((due_on - today) / 7.0)).to_f
  end

  # Quanto andou por semana nas últimas leituras (reta de mínimos quadrados).
  def current_pace
    points = pace_points
    return if points.map(&:first).uniq.size < 2
    xs = points.map { |d, _| d.jd.to_f }
    ys = points.map { |_, v| v.to_f }
    mx = xs.sum / xs.size
    my = ys.sum / ys.size
    den = xs.sum { |x| (x - mx)**2 }
    (xs.zip(ys).sum { |x, y| (x - mx) * (y - my) } / den * 7).round(4)
  end

  # Quando chega ao alvo no ritmo atual; nil se já chegou ou se não anda para o lado certo.
  def projection
    pace = current_pace
    return if reached? || pace.nil? || (pace * sign) <= 0
    last_point.first + (remaining.to_f / pace.abs * 7).ceil
  end

  def on_pace?
    return true if reached?
    date = projection
    !!(date && due_on && date <= due_on)
  end

  # Números do painel (tela, MCP e API usam o mesmo cálculo).
  def stats(today = Date.current)
    {
      id:, name:, unit:, objective_id:, parent_id:, direction:, proposed:, batch_id:,
      start_value: start_value.to_f, target_value: target_value.to_f, current_value: current_value.to_f,
      start_on: start_on&.iso8601, due_on: due_on&.iso8601, last_read_on: last_point&.first&.iso8601,
      progress: progress.round(4), remaining: remaining.to_f, reached: reached?,
      required_pace: required_pace(today)&.round(4), current_pace:, projection: projection&.iso8601, on_pace: on_pace?
    }
  end

  private
    def sign = up? ? 1 : -1

    # Leituras da janela; o ponto de partida entra quando tem data e cai na janela.
    def pace_points
      points = series
      return points if points.empty?
      from = points.last.first - PACE_WINDOW
      points = points.select { |d, _| d >= from }
      points.unshift([ start_on, start_value ]) if start_on && start_on >= from && start_on < points.first.first
      points
    end

    def parent_in_same_tree
      return unless parent_id
      errors.add(:parent, :invalid) if parent_id == id || (persisted? && descendant_ids.include?(parent_id))
    end

    def descendant_ids = children.flat_map { [ it.id ] + it.send(:descendant_ids) }

    # Métrica aceita com leituras fica: os números são histórico. Proposta leva as leituras junto.
    def keep_readings
      return MetricReading.where(metric_id: id).delete_all if proposed?
      return unless readings.exists?
      errors.add(:base, :has_readings)
      throw :abort
    end
end
