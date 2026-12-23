# Ideia: uma opção para o card, com nota no método de priorização do projeto (Prioritization). "Usar" a ideia cria uma subtarefa (card filho)
# com o título dela, ligada à ideia de origem (cards.solution_id, que leva a nota); a ideia
# sai da lista de ideias. Cancelar essa subtarefa devolve a ideia para a lista.
class Solution < ApplicationRecord
  include Assignable

  belongs_to :card, touch: true
  # A subtarefa criada ao usar a ideia.
  has_one :subtask, class_name: "Card", foreign_key: :solution_id, inverse_of: :source_idea, dependent: :nullify

  normalizes :title, :evidence, :ready_criteria, :fallback_plan, with: ->(v) { v.strip }
  # Categoria vazia é sem categoria.
  normalizes :moscow, with: ->(v) { v.to_s.strip.presence }, apply_to_nil: false

  validates :title, presence: true
  validates :impact, :confidence, :ease, numericality: { in: 0..10, only_integer: true }
  # RICE: alcance (pessoas por período) e esforço (pessoas-semana).
  validates :reach, numericality: { only_integer: true, in: 0..1_000_000_000 }, allow_nil: true
  validates :effort, numericality: { greater_than: 0, less_than: 100_000_000 }, allow_nil: true
  # WSJF: urgência e redução de risco (ou oportunidade), de 1 a 10.
  validates :urgency, :risk_reduction, numericality: { in: 0..10, only_integer: true }, allow_nil: true
  # MoSCoW: must, should, could ou wont.
  validates :moscow, inclusion: { in: Prioritization::MOSCOW.keys }, allow_nil: true
  # Ideia em uso leva a nota da subtarefa: só sai da lista depois de cancelada a subtarefa.
  validate :not_in_use, if: -> { discarded_at_changed? && discarded? }

  # O título das ideias entra no vetor de significado do card.
  after_commit -> { card.embed_later }, if: -> { saved_change_to_title? || saved_change_to_discarded_at? }, on: %i[create update]
  after_commit -> { card&.embed_later }, on: :destroy

  scope :kept, -> { where(discarded_at: nil) }
  scope :discarded, -> { where.not(discarded_at: nil) }

  def discarded? = discarded_at.present?

  # Remover só marca (soft delete): notas, campos, posição e responsáveis ficam para o
  # "Desfazer". Removidas não são apagadas depois: o histórico aponta para elas
  # (activity_logs.solution_id) e apagar mexeria nos registros, que só acrescentam.
  def discard!
    return self if discarded?
    transaction do
      update!(discarded_at: Time.current)
      card.log!(kind: "acao", what: "idea.removed", to: title, solution: self)
    end
    self
  end

  def restore!
    return self unless discarded?
    transaction do
      update!(discarded_at: nil)
      card.log!(kind: "acao", what: "idea.restored", to: title, solution: self)
    end
    self
  end

  def noun = "idea"

  def ice = [ impact, confidence, ease ]
  # Campos de todos os métodos: trocar o método não apaga nada.
  def values = { impact:, confidence:, ease:, reach:, effort:, urgency:, risk_reduction:, moscow: }
  def score = card.project.score_of(values)
  def decision = card.project.decision_of(values)
  def quadrant = Prioritization.quadrant(values)

  # Usar a ideia: vira subtarefa do card (título, primeiro responsável que é membro e datas).
  # Já usada, devolve a subtarefa que existe.
  def use!(creator: Current.user)
    return subtask if in_use && subtask && !subtask.canceled?
    transaction do
      owner = assignees.find { card.project.memberships.exists?(user_id: it.id) }
      sub = subtask&.canceled? ? subtask.tap { it.reopen! } : card.add_subtask!({ title:, owner_id: owner&.id, starts_on:, due_date: due_on, solution_id: id }.compact, creator:)
      claim!
      sub
    end
  end

  # Deixar de usar: cancela a subtarefa aberta, e a ideia volta para a lista.
  def unuse!
    return release! unless subtask && !subtask.canceled?
    subtask.cancel!(nil)
  end

  # Marca a ideia como usada ou livre (chamados por use!/unuse! e por Card#cancel!/reopen!).
  def claim!
    return if in_use
    update!(in_use: true)
    card.log!(kind: "acao", what: "idea.used", to: title, solution: self)
  end

  def release!
    return unless in_use
    update!(in_use: false)
    card.log!(kind: "acao", what: "idea.returned", to: title, solution: self)
  end

  # Edita e registra no histórico cada campo que mudou.
  def update_logged!(attrs)
    transaction do
      before = log_snapshot
      update!(attrs)
      reload
      log_snapshot.each { |key, value| log!("solution.#{key}", before[key], value) if before[key] != value }
    end
  end

  private
    def not_in_use = in_use && errors.add(:base, :in_use)

    # Método que vale para a nota (a chave do histórico: solution.ice, solution.rice...).
    def scoring_method = card.project.scoring_method

    def log!(what, from, to) = card.log!(kind: "acao", what:, from:, to:, solution: self)

    # Valores neutros que vão para o histórico quando a ideia muda.
    def log_snapshot
      {
        "title" => title, scoring_method => Prioritization.raw(scoring_method, values), "evidence" => evidence.to_s,
        "assignees" => assignee_names, "starts_on" => starts_on&.iso8601.to_s, "due_on" => due_on&.iso8601.to_s,
        "ready_criteria" => ready_criteria.to_s, "fallback_plan" => fallback_plan.to_s
      }
    end
end
