require "application_system_test_case"

# Cronômetro no card e no Fazer, horas lançadas à mão e a seção Tempo do BI.
class TimeTrackingTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    Current.reset
  end

  test "liga e para o cronômetro pela gaveta do card e pelo Fazer" do
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    click_on "Horas lançadas"
    click_on "Ligar cronômetro em Pedidos se perdem"
    assert_text "Cronômetro ligado"
    assert_selector "button[aria-pressed=true][aria-label='Parar cronômetro de Pedidos se perdem']"
    entry = users(:one).time_entries.running.first
    assert_equal [ @card.id, "board" ], [ entry.card_id, entry.via ]

    visit project_path(@project, view: "fazer")
    within("[role=status]", text: "Cronômetro em Pedidos se perdem") { click_on "Parar cronômetro de Pedidos se perdem" }
    assert_text "Cronômetro parado"
    assert_empty users(:one).time_entries.running
  end

  test "lança horas à mão, edita a estimativa e vê a seção Tempo no BI" do
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    click_on "Horas lançadas"
    fill_in "Estimativa em horas", with: "3"
    find_field("Estimativa em horas").send_keys(:enter)
    assert_text "de 3 h estimadas"
    click_on "Lançar horas"
    fill_in "Das", with: "09:00"
    fill_in "Até", with: "10:30"
    click_on "Salvar horas"
    assert_text "Tempo registrado"
    assert_text "1,5 h lançadas"
    assert_equal 5400, @card.time_entries.sole.seconds

    visit project_path(@project, view: "bi")
    assert_selector "h2", text: "Tempo"
    assert_text "Tempo médio por etapa"
    assert_text "Estimado x real"
  end
end
