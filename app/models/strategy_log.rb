# Histórico das metas da empresa. Os objetivos ficam acima dos projetos, então não cabem
# no ActivityLog (que pertence a um projeto): esta é uma cadeia própria, com o mesmo esquema.
# Só acrescenta; cada registro leva o hash do anterior. Valores neutros (chaves, números,
# datas ISO, nomes como digitados); o cliente traduz o "what".
class StrategyLog < ApplicationRecord
  # Trava só desta cadeia (pg_advisory_xact_lock): dois registros ao mesmo tempo não pegam o mesmo seq.
  LOCK_KEY = 72_017

  belongs_to :actor, class_name: "User", optional: true

  inertia_broadcasts_to ->(_) { Strategy::STREAM }

  validates :what, :subject_type, :actor_name, :seq, :digest, presence: true

  before_destroy { raise ActiveRecord::ReadOnlyRecord, "O histórico não pode ser apagado" }

  def readonly? = persisted?

  def self.record!(subject:, what:, from: nil, to: nil, label: nil, actor: Current.user, via: Current.via)
    transaction do
      connection.execute("SELECT pg_advisory_xact_lock(#{LOCK_KEY})")
      last = reorder(seq: :desc).first
      log = new(
        subject_type: subject.class.name, subject_id: subject.id, objective_id: objective_of(subject),
        project_id: (subject.card.project_id if subject.is_a?(CardMetric)), proposed: proposed?(subject),
        label: (label || subject.try(:log_label)).to_s.presence, what:,
        from_value: from.to_s.presence, to_value: to.to_s.presence,
        actor:, actor_name: actor&.name || "Rumo", via: via.presence,
        seq: (last&.seq || 0) + 1, created_at: Time.current.change(usec: 0)
      )
      log.digest = log.compute_digest(last&.digest.to_s)
      log.save!
      log
    end
  end

  # Quem lê o histórico: proposta só para quem edita; ligação só para quem está no projeto do card.
  def self.visible_to(permission)
    scope = permission.can_edit? ? all : where(proposed: false)
    scope.where(project_id: nil).or(scope.where(project_id: permission.user.projects.select(:id)))
  end

  def self.proposed?(subject) = !!(subject.is_a?(MetricReading) ? subject.metric.proposed : subject.try(:proposed))

  def self.objective_of(subject)
    case subject
    when Objective then subject.id
    when Metric then subject.objective_id
    when MetricReading then subject.metric.objective_id
    when CardMetric then subject.metric.objective_id
    end
  end

  # Confere a cadeia inteira, como Project#activity_intact?.
  def self.intact?
    prev = ""
    reorder(:seq).each_with_index.all? do |log, i|
      ok = log.seq == i + 1 && log.digest == log.compute_digest(prev)
      prev = log.digest
      ok
    end
  end

  def compute_digest(previous)
    payload = [ previous, seq, created_at.utc.iso8601, actor_name, subject_type, subject_id, objective_id, project_id, proposed, label, what, from_value, to_value, via ].join("|")
    Digest::SHA256.hexdigest(payload)
  end

  def to_h = { seq:, at: created_at.iso8601, by: actor_name, what:, subject: subject_type, label:, from: from_value, to: to_value, via: }
end
