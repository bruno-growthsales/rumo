require "test_helper"

# Resultado esperado: o KPI vale pelo texto antigo ou por uma métrica das Metas ligada;
# a subtarefa não pede métrica, meta nem medição (mede pelo card pai).
class OutcomeRequirementsTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project
    @card = planned_card(@project)
    @card.update!(kpi: "")
    objective = Objective.create!(title: "Crescer com margem")
    @metric = Metric.create!(objective:, name: "Pedidos perdidos", unit: "pedidos", target_value: 2)
  end

  def kpi_ok?(card) = card.reload.requirements.find { it[:key] == "kpi" }&.dig(:ok)

  test "kpi falta sem texto e sem métrica; uma métrica ligada resolve" do
    assert_equal false, kpi_ok?(@card)
    CardMetric.create!(card: @card, metric: @metric)
    assert kpi_ok?(@card)
    assert_empty @card.reload.missing
  end

  test "métrica só proposta não conta" do
    CardMetric.create!(card: @card, metric: @metric, proposed: true, batch_id: "ia")
    assert_equal false, kpi_ok?(@card)
  end

  test "o texto antigo continua valendo" do
    @card.update!(kpi: "Pedidos perdidos por semana")
    assert kpi_ok?(@card)
  end

  test "subtarefa não pede métrica, meta nem medição" do
    child = @project.cards.create!(title: "Treinar o time", parent: @card, area: @project.areas.first)
    child.update_columns(stage: Card.stages[:planning])
    keys = child.reload.requirements.map { it[:key] }
    assert_empty keys & %w[kpi goal measure_start measure_end]
    assert_includes keys, "owner"
  end

  test "estimativa aceita tempo como se fala e guarda horas" do
    @card.update!(estimate_hours: "1h20")
    assert_equal BigDecimal("1.33"), @card.reload.estimate_hours
    @card.update!(estimate_hours: "45min")
    assert_equal BigDecimal("0.75"), @card.reload.estimate_hours
    assert_not @card.update(estimate_hours: "muito")
    assert @card.errors.of_kind?(:estimate_hours, :not_a_number)
    assert_equal "0.75", @card.activity_logs.where(what: "field.estimate_hours").reorder(:seq).last.to_value
  end
end
