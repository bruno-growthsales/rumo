# Tempo registrado à mão ou pelo cronômetro, opcional: o Rumo já tira o tempo de cada
# etapa do histórico (TimeReport). Cada pessoa tem no máximo um cronômetro aberto.
class TimeEntry < ApplicationRecord
  SOURCES = %w[timer manual].freeze

  belongs_to :card
  belongs_to :user

  inertia_broadcasts_to ->(entry) { entry.card.project }

  normalizes :note, with: ->(v) { v.strip.presence }

  validates :started_at, presence: true
  validates :source, inclusion: { in: SOURCES }
  validates :note, length: { maximum: 500 }
  validate :ends_after_start
  validate :user_in_project, on: :create

  scope :running, -> { where(ended_at: nil) }

  # Lançamento pela duração ("1h30", "45min"): o cliente manda o texto e o dia.
  # Hoje termina agora; outro dia, começa às 9h. Ao editar, mantém o início.
  # O dia e as horas valem no fuso do Rumo (Brasília, config.time_zone), qualquer que seja o
  # do servidor ou o do navegador: "hoje" é Date.current, e "2026-03-02T09:00" é 9h em Brasília.
  attr_reader :duration, :day
  before_validation :apply_duration, if: -> { @duration }
  validate :duration_readable, if: -> { @duration }
  validate :day_not_in_future, if: -> { @duration && !persisted? }

  def duration=(text)
    @duration = text.to_s.presence
  end

  def day=(value)
    @day = value.presence && Date.iso8601(value.to_s)
  rescue Date::Error
    @day = nil
  end

  # Liga o cronômetro no card; o que estiver aberto (em qualquer card) fecha agora.
  def self.start!(user:, card:, via: Current.via, note: nil)
    now = Time.current.change(usec: 0)
    transaction do
      where(user:).running.lock.each { it.stop!(now) }
      create!(user:, card:, started_at: now, via:, note:, source: "timer")
    end
  end

  # Segundos de cada card ({card_id => s}); o cronômetro aberto conta até agora.
  def self.seconds_by_card(now = Time.current) = pluck(:card_id, :started_at, :ended_at).each_with_object(Hash.new(0)) { |(id, a, b), h| h[id] += ((b || now) - a).to_i }

  def running? = ended_at.nil?

  def stop!(at = Time.current) = update!(ended_at: [ at.change(usec: 0), started_at ].max)

  def seconds(now = Time.current) = ((ended_at || now) - started_at).to_i

  def to_h(now = Time.current)
    { id:, cardId: card_id, userId: user_id, startedAt: started_at.iso8601, endedAt: ended_at&.iso8601, source:, via:, note:, seconds: seconds(now) }
  end

  private
    def minutes = @minutes ||= Duration.minutes(@duration)

    def apply_duration
      return unless minutes&.positive?
      if persisted?
        self.ended_at = started_at + minutes.minutes
      else
        now = Time.current.change(usec: 0)
        start = day.nil? || day == Date.current ? now - minutes.minutes : day.in_time_zone.change(hour: 9)
        self.started_at = start
        self.ended_at = start + minutes.minutes
      end
    end

    def duration_readable
      errors.add(:duration, :invalid) unless minutes&.positive?
    end

    def day_not_in_future
      errors.add(:day, :in_future) if day && day > Date.current
    end

    def ends_after_start
      errors.add(:ended_at, :before_start) if started_at && ended_at && ended_at < started_at
    end

    def user_in_project
      errors.add(:user, :not_member) if card && user && !card.project.memberships.exists?(user_id: user.id)
    end
end
