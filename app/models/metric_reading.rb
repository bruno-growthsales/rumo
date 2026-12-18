# Valor de uma métrica numa data. Só acrescenta, como o histórico: leitura errada se corrige
# com outra leitura (a mais recente da mesma data vale). Vem da tela, do MCP ou da API.
class MetricReading < ApplicationRecord
  belongs_to :metric
  belongs_to :author, class_name: "User", optional: true

  inertia_broadcasts_to ->(_) { Strategy::STREAM }

  validates :value, numericality: true
  validates :read_on, :author_name, presence: true
  validate :not_in_future

  before_destroy { raise ActiveRecord::ReadOnlyRecord, "Leituras não podem ser apagadas" }
  after_create { StrategyLog.record!(subject: self, label: metric.name, what: "reading.recorded", to: "#{Strategy.num(value)}@#{read_on.iso8601}") }

  def readonly? = persisted?

  def to_h = { id:, value: value.to_f, read_on: read_on.iso8601, via:, by: author_name }

  private
    def not_in_future
      errors.add(:read_on, :in_future) if read_on && read_on > Date.current
    end
end
