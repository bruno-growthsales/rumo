# Passo: item de checklist. Fica direto num card (tarefa ou subtarefa) ou dentro de uma solução.
# Não há passo dentro de passo: para aprofundar, o passo vira subtarefa (to_subtask!).
class Step < ApplicationRecord
  include Assignable

  belongs_to :solution, optional: true, touch: true
  belongs_to :card, optional: true, touch: true

  normalizes :title, with: ->(v) { v.strip }
  validates :title, presence: true
  validate :card_or_solution
  validate :due_after_start

  # Campos editáveis um a um, com histórico (valores neutros: datas ISO, nomes).
  FIELDS = %w[title starts_on due_on assignee_ids].freeze

  # O card a que o passo pertence, direto ou pela solução.
  def owner_card = card || solution&.card

  # Edita e registra no histórico cada campo que mudou.
  def update_logged!(attrs)
    attrs = attrs.to_h.stringify_keys.slice(*FIELDS)
    attrs["assignee_ids"] = owner_card.member_ids_in(attrs["assignee_ids"]) if attrs.key?("assignee_ids")
    transaction do
      before = snapshot
      update!(attrs)
      reload
      # O título mostra qual passo mudou; nos outros campos ele vai junto do valor novo.
      snapshot.each do |key, value|
        next if before[key] == value
        key == "title" ? log!("step.title", before[key], value) : log!("step.#{key}", before[key], [ title, value.presence ].compact.join(" · "))
      end
    end
    self
  end

  # Marca e desmarca. Passo de solução também atualiza a solução (concluída quando todos estão).
  def toggle_logged!(done = !self.done)
    return self if done == self.done
    if solution
      solution.toggle_step_logged!(self)
      return reload
    end
    transaction do
      update!(done:)
      log!("step.done.#{done ? 'on' : 'off'}", nil, title)
    end
    self
  end

  def remove_logged!
    transaction do
      log!("step.removed", nil, title)
      destroy!
      solution&.reload&.sync_done_from_steps!
    end
  end

  # O passo vira subtarefa (card filho do card do passo): leva o título, o primeiro
  # responsável (se for do projeto) e as datas; o passo sai da lista.
  def to_subtask!(creator: Current.user)
    parent = owner_card
    transaction do
      owner = assignees.find { |u| parent.project.memberships.exists?(user_id: u.id) }
      child = parent.project.create_card!({ title:, parent_id: parent.id, owner_id: owner&.id, starts_on:, due_date: due_on, area_id: parent.area_id }.compact, creator:)
      log!("step.to_subtask", nil, title)
      destroy!
      solution&.reload&.sync_done_from_steps!
      child
    end
  end

  private
    def log!(what, from, to) = owner_card.log!(kind: "acao", what:, from:, to:, solution:)

    def snapshot
      { "title" => title, "starts_on" => starts_on&.iso8601.to_s, "due_on" => due_on&.iso8601.to_s, "assignee_ids" => assignee_names }
    end

    def card_or_solution
      errors.add(:base, :card_or_solution) unless (card_id || card).present? ^ (solution_id || solution).present?
    end

    def due_after_start
      errors.add(:due_on, :before_start) if starts_on && due_on && due_on < starts_on
    end
end
