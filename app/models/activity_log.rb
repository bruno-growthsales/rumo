# Histórico do projeto. Só acrescenta: cada registro leva um hash calculado
# com o hash do anterior, então qualquer alteração quebra a sequência.
class ActivityLog < ApplicationRecord
  KINDS = %w[etapa campo pessoa prazo meta acao nota].freeze

  belongs_to :project
  belongs_to :card, optional: true
  belongs_to :solution, optional: true
  belongs_to :actor, class_name: "User", optional: true

  inertia_broadcasts_to :project

  validates :kind, inclusion: { in: KINDS }
  validates :what, :actor_name, :seq, :digest, presence: true

  before_destroy { raise ActiveRecord::ReadOnlyRecord, "O histórico não pode ser apagado" }

  def readonly? = persisted?

  def self.record!(card:, kind:, what:, from: nil, to: nil, solution: nil, stage: nil, actor: Current.user, via: Current.via)
    project = card.project
    project.with_lock do
      last = project.activity_logs.reorder(seq: :desc).first
      log = new(
        project:, card:, solution:, actor:, kind:, what:, stage:,
        actor_name: actor&.name || "Rumo", via: via.presence,
        from_value: from.to_s.presence, to_value: to.to_s.presence,
        seq: (last&.seq || 0) + 1, created_at: Time.current.change(usec: 0)
      )
      log.digest = log.compute_digest(last&.digest.to_s)
      log.save!
      log
    end
  end

  # Quantas vezes o prazo de cada solução foi remarcado ({solution_id => n}).
  # Só conta mudança de um prazo que já existia; definir o primeiro não é remarcar.
  def self.due_moves = unscope(:order).where(what: "solution.due_on").where.not(from_value: nil).group(:solution_id).count

  def compute_digest(previous)
    payload = [ previous, seq, created_at.utc.iso8601, actor_name, card_id, kind, what, from_value, to_value, via ].join("|")
    Digest::SHA256.hexdigest(payload)
  end
end
