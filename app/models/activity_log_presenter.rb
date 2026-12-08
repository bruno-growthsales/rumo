module ActivityLogPresenter
  module_function

  def call(l)
    { seq: l.seq, at: l.created_at.iso8601, by: l.actor_name, kind: l.kind, what: l.what, from: l.from_value, to: l.to_value,
      via: l.via, solutionId: l.solution_id, stage: l.stage, cardId: l.card_id, cardTitle: l.card&.title, digest: l.digest }
  end
end
