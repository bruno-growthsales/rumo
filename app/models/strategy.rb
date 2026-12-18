# Metas da empresa: valem para a instância inteira (cada instalação é uma empresa), acima
# dos projetos. Aqui ficam o canal de tempo real e as operações em lote das propostas da IA.
module Strategy
  STREAM = "strategy".freeze

  module_function

  # Número neutro para o histórico e o JSON: 1000.0 vira "1000", 12.5 fica "12.5".
  def num(value)
    return if value.nil?
    d = value.to_d
    d.frac.zero? ? d.to_i.to_s : d.to_s("F")
  end

  # Itens ainda propostos de um lote (os já aceitos ficam de fora).
  def proposed_in(batch_id)
    { objectives: Objective.proposed.where(batch_id:), metrics: Metric.proposed.where(batch_id:), card_metrics: CardMetric.proposed.where(batch_id:) }
  end

  def accept_batch!(batch_id)
    ApplicationRecord.transaction { proposed_in(batch_id).values.sum { |scope| scope.each(&:accept!).size } }
  end

  # Desfazer lote: remove só o que ainda está proposto. Ligações antes das métricas, métricas
  # antes dos objetivos. Leituras lançadas numa métrica proposta saem com ela.
  def undo_batch!(batch_id)
    items = proposed_in(batch_id)
    ApplicationRecord.transaction do
      removed = items[:card_metrics].each(&:destroy!).size
      removed += items[:metrics].each { it.reload.destroy! }.size
      removed + items[:objectives].each(&:destroy!).size
    end
  end

  # Lotes com algo ainda proposto, do mais novo para o mais antigo.
  def pending_batches
    [ Objective, Metric, CardMetric ].flat_map { |model| model.proposed.group(:batch_id).pluck(:batch_id, Arel.sql("COUNT(*)"), Arel.sql("MAX(created_at)")) }
      .group_by(&:first)
      .map { |batch_id, rows| { batch_id:, count: rows.sum(&:second), at: rows.map(&:third).max.iso8601 } }
      .sort_by { it[:at] }.reverse
  end
end
