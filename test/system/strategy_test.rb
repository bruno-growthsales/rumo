require "application_system_test_case"

# Tela de metas: strategist cria pilar, objetivo, métrica, lança leitura e liga iniciativa;
# quem só lê vê o painel sem os formulários.
class StrategySystemTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), leitor: users(:two))
    @card = @project.cards.create!(title: "Lembrete de reunião", area: @project.areas.first)
    users(:one).update!(strategist: true)
    Current.reset
  end

  test "strategist monta o objetivo e acompanha o número" do
    sign_in users(:one)
    # Navegador num fuso bem à frente de Brasília (na CI, UTC): o "hoje" do formulário de
    # leitura segue o do servidor; com o relógio local a leitura saía no futuro e era recusada.
    page.driver.browser.page.command("Emulation.setTimezoneOverride", timezoneId: "Pacific/Kiritimati")
    click_on "Metas"
    assert_text "Metas da empresa"
    fill_in "Nome do pilar", with: "Crescimento"
    click_on "Novo pilar"
    assert_selector "h2", text: "Crescimento"
    fill_in "Novo objetivo: Crescimento", with: "1.000 clientes pagantes"
    click_on "Novo objetivo"
    click_on "1.000 clientes pagantes"

    assert_text "Este objetivo ainda não tem métrica"
    click_on "Nova métrica"
    fill_in "Nome", with: "Clientes pagantes"
    fill_in "Unidade", with: "clientes"
    fill_in "Partida", with: "320"
    fill_in "Alvo", with: "1000"
    click_on "Salvar"
    assert_selector "article h3", text: "Clientes pagantes"

    within "form[aria-label='Registrar leitura: Clientes pagantes']" do
      fill_in "Valor", with: "410"
      click_on "Registrar"
    end
    assert_text "Leitura registrada"
    assert_text "590 clientes"
    assert_field "Valor", with: ""

    # Recusada pelo servidor (aqui, data no futuro sem a trava do campo): o motivo aparece.
    within "form[aria-label='Registrar leitura: Clientes pagantes']" do
      page.execute_script("document.querySelector('form[aria-label=\"Registrar leitura: Clientes pagantes\"] input[type=date]').removeAttribute('max')")
      fill_in "Valor", with: "500"
      fill_in "Data", with: Date.current + 2
      click_on "Registrar"
      assert_selector "[role=alert]", text: "no futuro"
    end
    assert_text "590 clientes"

    click_on "Nova alavanca"
    fill_in "Nome", with: "Presença nas reuniões"
    fill_in "Alvo", with: "90"
    click_on "Salvar"
    assert_text "Alavancas sem iniciativa"
    within "article[aria-label='Presença nas reuniões']" do
      click_on "Ligar card"
    end
    find("[role=option]", text: "Lembrete de reunião").click
    assert_no_text "Alavancas sem iniciativa"
    assert_link "Lembrete de reunião"
    assert_text "Iniciativa ligada"
  end

  test "quem só lê vê o painel sem editar" do
    objective = Objective.create!(title: "Margem de 30%")
    objective.metrics.create!(name: "Margem", unit: "%", start_value: 20, target_value: 30).record!(value: 24)
    sign_in users(:two)
    visit objectives_path
    click_on "Margem de 30%"
    assert_selector "article h3", text: "Margem"
    assert_text "6%"
    assert_no_button "Nova métrica"
    assert_no_selector "form[aria-label^='Registrar leitura']"
  end
end
