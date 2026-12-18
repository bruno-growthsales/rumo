require "test_helper"

# Topo do card: tempo lançado pela duração ("1h30", "45min"), estimativa como tempo e a
# métrica das Metas ligada por quem edita o card (Resultado esperado).
class CardChipsTest < ActionDispatch::IntegrationTest
  VIA = { "X-Rumo-Via" => "card" }.freeze

  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @card = @project.cards.create!(title: "Pedidos se perdem", area: @project.areas.first)
    objective = Objective.create!(title: "Crescer com margem")
    @metric = Metric.create!(objective:, name: "Pedidos perdidos", unit: "pedidos", target_value: 2)
  end

  test "lança tempo pela duração: hoje termina agora, outro dia começa às 9h" do
    sign_in_as users(:one)
    freeze_time
    post card_time_entries_path(@card), params: { duration: "1h30", day: Date.current.iso8601, note: "Reunião" }, headers: VIA
    entry = @card.time_entries.sole
    assert_equal [ 5400, "manual", "card", "Reunião" ], [ entry.seconds, entry.source, entry.via, entry.note ]
    assert_equal Time.current.change(usec: 0), entry.ended_at

    post card_time_entries_path(@card), params: { duration: "45min", day: (Date.current - 2).iso8601 }, headers: VIA
    old = @card.time_entries.order(:started_at).first
    assert_equal [ 2700, 9 ], [ old.seconds, old.started_at.hour ]
    assert_equal Date.current - 2, old.started_at.to_date
  end

  test "duração que não dá pra ler volta com erro e nada é lançado" do
    sign_in_as users(:one)
    post card_time_entries_path(@card), params: { duration: "um tempão" }, headers: VIA
    assert_response :redirect
    assert_empty TimeEntry.all
    assert_match "Use 45min", session[:inertia_errors].with_indifferent_access[:duration]
  end

  test "editar a duração mantém o início" do
    sign_in_as users(:one)
    post card_time_entries_path(@card), params: { duration: "1h" }, headers: VIA
    entry = @card.time_entries.sole
    start = entry.started_at
    patch time_entry_path(entry), params: { duration: "2h", note: "Mais" }, headers: VIA
    assert_equal [ start, 7200, "Mais" ], [ entry.reload.started_at, entry.seconds, entry.note ]
  end

  test "estimativa como tempo e horas lançadas só das entradas fechadas" do
    sign_in_as users(:one)
    patch card_path(@card), params: { estimate_hours: "1h20" }, headers: VIA
    assert_equal BigDecimal("1.33"), @card.reload.estimate_hours
    post card_time_entries_path(@card), params: { duration: "30m" }, headers: VIA
    post card_timer_path(@card), headers: VIA
    get project_path(@project)
    data = inertia_props["project"]["cards"].find { it["id"] == @card.id }
    assert_equal [ 1.33, 0.5 ], [ data["estimateHours"], data["trackedHours"] ]
  end

  test "quem edita o card liga e desliga uma métrica; vai pro histórico do card" do
    sign_in_as users(:two)
    get metrics_path, as: :json
    assert_equal [ "Pedidos perdidos" ], response.parsed_body.map { it["name"] }
    assert_equal "pedidos", response.parsed_body.first["unit"]

    post card_metrics_path, params: { card_id: @card.id, metric_id: @metric.id }, headers: VIA
    link = CardMetric.sole
    assert_equal [ @card, @metric, false ], [ link.card, link.metric, link.proposed ]
    log = @card.activity_logs.find_by!(what: "metric.linked")
    assert_equal [ "Pedidos perdidos", "card" ], [ log.to_value, log.via ]

    get project_path(@project)
    data = inertia_props["project"]["cards"].find { it["id"] == @card.id }
    assert_equal [ link.id, "Pedidos perdidos", "pedidos" ], data["metrics"].first.values_at("linkId", "name", "unit")

    delete card_metric_path(link), headers: VIA
    assert_empty CardMetric.all
    assert @card.activity_logs.exists?(what: "metric.unlinked")
    assert @project.activity_intact?
  end

  test "leitor não liga métrica no card" do
    reader = build_project(admin: users(:one), leitor: users(:two))
    card = reader.cards.create!(title: "Lido", area: reader.areas.first)
    sign_in_as users(:two)
    post card_metrics_path, params: { card_id: card.id, metric_id: @metric.id }, headers: VIA
    assert_empty CardMetric.all
  end
end
