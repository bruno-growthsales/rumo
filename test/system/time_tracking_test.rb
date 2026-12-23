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
    card_drawer_settled
    # O play fica no próprio chip de tempo, no topo do card.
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

  test "lança 1h30 e 45min pelo chip, define a estimativa e vê a seção Tempo no BI" do
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    card_drawer_settled
    chip = ->(text) { "[role=dialog] button[aria-label='Tempo de Pedidos se perdem: #{text}']" }
    find(chip.("Tempo")).click
    within("[data-slot=popover-content]") do
      click_on "Estimativa"
      fill_in "Estimativa total", with: "3h"
      assert_text "Leu como 3h"
      click_on "Salvar estimativa"
    end
    assert_selector chip.("0min / 3h")

    [ [ "1h30", "1h30 / 3h" ], [ "45min", "2h15 / 3h" ] ].each do |typed, total|
      find("[data-testid=time-chip] button[aria-haspopup=dialog]").click
      within("[data-slot=popover-content]") do
        click_on "Lançar tempo"
        fill_in "Quanto tempo?", with: typed
        click_on "Lançar"
      end
      assert_selector chip.(total)
    end
    assert_equal [ 2700, 5400 ], @card.time_entries.map(&:seconds).sort
    assert_equal BigDecimal("3"), @card.reload.estimate_hours

    find(chip.("2h15 / 3h")).click
    within("[data-slot=popover-content]") do
      click_on "Lançar tempo"
      fill_in "Quanto tempo?", with: "um tempão"
      assert_text "Não deu pra ler"
      assert_button "Lançar", disabled: true
      click_on "Voltar"
      click_on "Ver lançamentos"
      assert_selector "li", text: "1h30"
      assert_selector "li", text: "45min"
    end

    visit project_path(@project, view: "bi")
    assert_selector "h2", text: "Tempo"
    assert_text "Tempo médio por etapa"
    assert_text "Estimado x real"
  end

  test "lançamento manual no dia de Brasília, mesmo com o navegador em outro fuso" do
    sign_in users(:one)
    # Fuso bem à frente de Brasília: a partir das 7h de lá, o dia local já é o seguinte.
    page.driver.browser.page.command("Emulation.setTimezoneOverride", timezoneId: "Pacific/Kiritimati")
    visit project_path(@project, card: @card.id)
    card_drawer_settled
    find("[role=dialog] button[aria-label='Tempo de Pedidos se perdem: Tempo']").click
    within("[data-slot=popover-content]") do
      click_on "Lançar tempo"
      assert_field "Dia", with: Date.current.iso8601
      fill_in "Quanto tempo?", with: "1h"
      click_on "Lançar"
    end
    assert_selector "[role=dialog] button[aria-label='Tempo de Pedidos se perdem: 1h']"
    assert_equal Time.current.to_date, @card.time_entries.sole.ended_at.to_date

    find("[role=dialog] button[aria-label='Tempo de Pedidos se perdem: 1h']").click
    within("[data-slot=popover-content]") do
      click_on "Ver lançamentos"
      I18n.with_locale(:"pt-BR") { assert_selector "li", text: "Ana Souza · #{Fmt.date(@card.time_entries.sole.started_at.to_date)}" }
    end
  end
end
