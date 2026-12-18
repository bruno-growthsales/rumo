require "test_helper"

# Cronômetro e horas lançadas: quem pode, um aberto por pessoa, edição só de quem lançou.
class TimeEntriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @card = @project.cards.create!(title: "Pedidos se perdem", area: @project.areas.first)
    @other = @project.cards.create!(title: "Notas atrasam", area: @project.areas.first)
  end

  test "liga, troca de card e para o cronômetro, com a origem da tela" do
    sign_in_as users(:one)
    post card_timer_path(@card), headers: { "X-Rumo-Via" => "card" }
    first = users(:one).time_entries.running.first
    assert_equal [ @card.id, "card", "timer" ], [ first.card_id, first.via, first.source ]
    post card_timer_path(@other), headers: { "X-Rumo-Via" => "do" }
    assert_not first.reload.running?
    assert_equal @other.id, users(:one).time_entries.running.first.card_id
    delete timer_path
    assert_empty users(:one).time_entries.running
  end

  test "cronômetro aberto vem nos dados de toda tela" do
    sign_in_as users(:one)
    post card_timer_path(@card)
    get project_path(@project)
    assert_equal @card.id, inertia_props["timer"]["cardId"]
  end

  test "leitor não liga cronômetro nem lança horas; projeto alheio nem aparece" do
    reader = build_project(admin: users(:two), leitor: users(:one))
    card = reader.cards.create!(title: "Lido", area: reader.areas.first)
    sign_in_as users(:one)
    post card_timer_path(card)
    assert_redirected_to root_path
    post card_time_entries_path(card), params: { started_at: 2.hours.ago.iso8601, ended_at: 1.hour.ago.iso8601 }
    assert_empty TimeEntry.all

    alien = build_project(admin: users(:two)).cards.create!(title: "Segredo", area: Area.last)
    post card_timer_path(alien)
    assert_response :not_found
  end

  test "lança, edita e apaga a própria entrada; a de outra pessoa não" do
    sign_in_as users(:two)
    post card_time_entries_path(@card), params: { started_at: "2026-03-02T09:00", ended_at: "2026-03-02T11:30", note: "Reunião" }
    entry = TimeEntry.last
    assert_equal [ "manual", 9000, "Reunião" ], [ entry.source, entry.seconds, entry.note ]
    patch time_entry_path(entry), params: { ended_at: "2026-03-02T10:00" }
    assert_equal 3600, entry.reload.seconds

    sign_in_as users(:one)
    patch time_entry_path(entry), params: { ended_at: "2026-03-02T23:00" }
    assert_equal 3600, entry.reload.seconds, "admin do projeto também não mexe na entrada alheia"
    delete time_entry_path(entry)
    assert TimeEntry.exists?(entry.id)

    sign_in_as users(:two)
    delete time_entry_path(entry)
    assert_not TimeEntry.exists?(entry.id)
  end

  test "fim antes do início volta com erro" do
    sign_in_as users(:one)
    post card_time_entries_path(@card), params: { started_at: "2026-03-02T11:00", ended_at: "2026-03-02T09:00" }
    assert_empty TimeEntry.all
  end

  test "estimativa no card e a seção de tempo só no BI" do
    sign_in_as users(:one)
    patch card_path(@card), params: { estimate_hours: "6" }
    assert_equal 6, @card.reload.estimate_hours
    get project_path(@project)
    assert_nil inertia_props["timeReport"]
    get project_path(@project, view: "bi", days: 30)
    report = inertia_props["timeReport"]
    assert_equal 30, report["days"]
    assert_includes report["rows"].map { it["id"] }, @card.id
    assert_equal 6.0, inertia_props["project"]["cards"].find { it["id"] == @card.id }["estimateHours"]
  end
end
