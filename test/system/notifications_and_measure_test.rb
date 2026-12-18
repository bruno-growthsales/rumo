require "application_system_test_case"

# Sino de notificações em grupos e registro rápido do resultado em Medir.
class NotificationsAndMeasureTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    Current.reset
  end

  test "sino separa pendências de novidades e marca como lida só a que foi aberta" do
    Current.session = users(:one).sessions.create!
    @card.move_to!(2)
    # Predecessora aberta (fim-fim) trava o card em Executando.
    @project.cards.create!(title: "Contrato", area: @project.areas.first).link_to!(@card, kind: "blocks", dependency: "ff")
    Current.reset
    @card.comments.create!(user: users(:two), body: "@Ana Souza dá uma olhada")

    sign_in users(:one)
    click_on "Notificações, 2 novas"
    within("[data-slot=popover-content]") do
      assert_selector "h2", text: "Ana Souza"
      within("section[aria-label='Precisa de você']") { assert_text "Impedida" }
      within("section[aria-label='Novidades']") { click_on text: "Caio Lima mencionou você" }
    end

    assert_selector "button[aria-label='Notificações, 1 novas']"
    keys = users(:one).notification_reads.pluck(:key)
    assert_equal 1, keys.size
    assert_match(/\Ac\d+\z/, keys.first)
  end

  test "registrar resultado abre um popover e salva sem abrir o card" do
    @card.update_columns(stage: Card.stages[:measuring], measure_start: Date.current - 10, measure_end: Date.current - 1)

    sign_in users(:one)
    visit "/projects/#{@project.id}/medir"
    click_on "Registrar resultado de Pedidos se perdem"
    within("[data-slot=popover-content]") do
      fill_in "Resultado real", with: "1"
      click_on "Atingiu"
      click_on "Salvar resultado"
    end

    assert_no_selector "[data-slot=popover-content]"
    assert_no_selector "[role=dialog]"
    assert_selector "[data-goal]"
    assert_equal [ "1", "hit" ], [ @card.reload.result_real, @card.hit ]
    assert_equal "measure", @project.activity_logs.order(:seq).last.via
  end
end
