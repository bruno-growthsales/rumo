# Na etapa Ideia, cada item é uma ideia; dali em diante, uma solução.
class Solution < ApplicationRecord
  include Assignable

  belongs_to :card, touch: true
  has_many :steps, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :solution

  accepts_nested_attributes_for :steps, allow_destroy: true, reject_if: ->(a) { a[:title].blank? && a[:id].blank? }

  normalizes :title, :evidence, :ready_criteria, :fallback_plan, with: ->(v) { v.strip }

  validates :title, presence: true
  validates :impact, :confidence, :ease, numericality: { in: 0..10, only_integer: true }

  # No modo tarefas não há escolha entre ideias: toda subtarefa nasce em uso.
  before_validation(on: :create) { self.in_use = true if card&.project&.tasks? && !in_use_changed? }

  scope :kept, -> { where(discarded_at: nil) }
  scope :discarded, -> { where.not(discarded_at: nil) }

  def discarded? = discarded_at.present?

  # Remover só marca: passos e responsáveis ficam para o "Desfazer".
  def discard!
    transaction do
      card.log!(kind: "acao", what: "#{noun}.removed", to: title, solution: self)
      update!(discarded_at: Time.current)
    end
  end

  def restore!
    transaction do
      update!(discarded_at: nil)
      card.log!(kind: "acao", what: "#{noun}.restored", to: title, solution: self)
    end
  end

  # Na etapa Ideia o histórico fala em ideia; depois, em solução.
  def noun = card.idea? ? "idea" : "solution"

  def ice = [ impact, confidence, ease ]
  def score(mode = card.ice_mode) = Ice.score(ice, mode)
  def decision(mode = card.ice_mode) = Ice.decision(score(mode), mode)

  # Sem data própria, a solução usa o período dos passos.
  def effective_start = starts_on || steps.map(&:starts_on).compact.min
  def effective_due = due_on || steps.map(&:due_on).compact.max

  # No modo tarefas, em andamento em qualquer etapa antes de Finalizado.
  def doing? = in_use && !done && (card.project.tasks? ? card.stage_number < 4 : card.planning? || card.executing?)
  def late?(today = Date.current) = (card.project.tasks? || card.executing?) && doing? && effective_due.present? && effective_due < today
  def unassigned? = doing? && (assignees.empty? || effective_due.nil?)

  def involves?(user) = assigned_to?(user) || steps.any? { |s| s.assigned_to?(user) }

  TOGGLES = %w[in_use done blocked].freeze

  # Edita e registra no histórico cada campo que mudou.
  def update_logged!(attrs)
    transaction do
      before = log_snapshot
      update!(attrs)
      reload
      log_snapshot.each { |key, value| log!("solution.#{key}", before[key], value) if before[key] != value }
      sync_done_from_steps!
    end
  end

  # Liga e desliga: em uso, concluída, travada.
  def toggle_logged!(field)
    raise ArgumentError, field unless TOGGLES.include?(field.to_s)
    value = !self[field]
    transaction do
      update!(field => value)
      log!("solution.#{field}.#{value ? 'on' : 'off'}", nil, title)
    end
  end

  def toggle_step_logged!(step)
    transaction do
      step.update!(done: !step.done)
      log!("step.done.#{step.done ? 'on' : 'off'}", nil, step.title)
      reload.sync_done_from_steps!
    end
  end

  # Com passos, a solução está pronta quando todos estiverem.
  def sync_done_from_steps!
    return if steps.empty?
    all = steps.all?(&:done)
    return if all == done
    update!(done: all)
    card.log!(kind: "acao", what: all ? "solution.done.on" : "solution.done.off", to: title, solution: self)
  end

  private
    def log!(what, from, to) = card.log!(kind: "acao", what:, from:, to:, solution: self)

    # Valores neutros que vão para o histórico quando a solução muda.
    def log_snapshot
      list = steps.map { |st| [ st.title, st.assignee_names, [ st.starts_on, st.due_on ].compact.map(&:iso8601).join("/") ].compact_blank.join(" ") }.join("; ")
      {
        "title" => title, "ice" => Ice.raw(ice), "evidence" => evidence.to_s,
        "assignees" => assignee_names, "starts_on" => starts_on&.iso8601.to_s, "due_on" => due_on&.iso8601.to_s,
        "ready_criteria" => ready_criteria.to_s, "fallback_plan" => fallback_plan.to_s, "steps" => list,
        "usage" => in_use ? "in_use" : "queued"
      }
    end
end
