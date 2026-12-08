# Na etapa Ideia, cada item é uma ideia; dali em diante, uma solução.
class Solution < ApplicationRecord
  include Assignable

  belongs_to :card, touch: true
  has_many :steps, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :solution

  accepts_nested_attributes_for :steps, allow_destroy: true, reject_if: ->(a) { a[:title].blank? && a[:id].blank? }

  normalizes :title, :evidence, :ready_criteria, :fallback_plan, with: ->(v) { v.strip }

  validates :title, presence: true
  validates :impact, :confidence, :ease, numericality: { in: 0..10, only_integer: true }

  def ice = [ impact, confidence, ease ]
  def score(mode = card.ice_mode) = Ice.score(ice, mode)
  def decision(mode = card.ice_mode) = Ice.decision(score(mode), mode)

  # Sem data própria, a solução usa o período dos passos.
  def effective_start = starts_on || steps.map(&:starts_on).compact.min
  def effective_due = due_on || steps.map(&:due_on).compact.max

  def doing? = in_use && !done && (card.planning? || card.executing?)
  def late?(today = Date.current) = card.executing? && doing? && effective_due.present? && effective_due < today
  def unassigned? = doing? && (assignees.empty? || effective_due.nil?)

  def involves?(user) = assigned_to?(user) || steps.any? { |s| s.assigned_to?(user) }

  # Com passos, a solução está pronta quando todos estiverem.
  def sync_done_from_steps!
    return if steps.empty?
    all = steps.all?(&:done)
    return if all == done
    update!(done: all)
    card.log!(kind: "acao", what: all ? "solution.done.on" : "solution.done.off", to: title, solution: self)
  end
end
