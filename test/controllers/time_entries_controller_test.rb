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

  test "lançamento manual no fuso de Brasília, qualquer que seja o do servidor" do
    sign_in_as users(:one)
    # 2h30 UTC do dia 3 ainda é 23h30 do dia 2 em Brasília.
    travel_to Time.utc(2026, 3, 3, 2, 30) do
      post card_time_entries_path(@card), params: { duration: "1h", day: "2026-03-02" }, headers: { "X-Rumo-Via" => "card" }
      entry = TimeEntry.last
      assert_equal Time.current, entry.ended_at, "o dia 2 é hoje em Brasília: termina agora"
      assert_equal "2026-03-02T22:30:00-03:00", entry.started_at.iso8601

      # O dia 3 ainda não chegou em Brasília.
      assert_no_difference -> { TimeEntry.count } do
        post card_time_entries_path(@card), params: { duration: "1h", day: "2026-03-03" }
      end

      post card_time_entries_path(@card), params: { duration: "30min", day: "2026-03-01" }
      assert_equal "2026-03-01T09:00:00-03:00", TimeEntry.last.started_at.iso8601

      # Início e fim sem fuso valem como hora de Brasília.
      post card_time_entries_path(@card), params: { started_at: "2026-03-02T09:00", ended_at: "2026-03-02T10:00" }
      assert_equal Time.utc(2026, 3, 2, 12), TimeEntry.last.started_at
    end
  end
end
