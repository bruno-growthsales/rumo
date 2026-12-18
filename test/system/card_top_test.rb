require "application_system_test_case"

# Topo do card em chips (etapa, responsável, área, datas, saúde, tempo, dependências) e o
# Resultado esperado com a métrica das Metas.
class CardTopTest < ApplicationSystemTestCase
  SHOTS = ENV["RUMO_SHOTS"]

  setup do
    @project = build_project(admin: users(:one))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    @card.update!(kpi: "", goal: "")
    objective = Objective.create!(title: "Crescer com margem")
    @metric = Metric.create!(objective:, name: "Pedidos perdidos por semana", unit: "pedidos", start_value: 12, target_value: 2, direction: "down")
    Current.reset
  end

  # Fotos para conferir o visual (RUMO_SHOTS=pasta); espera a animação do painel.
  def shot(name) = SHOTS && sleep(0.6) && page.save_screenshot(File.join(SHOTS, "#{name}.png"))

  test "saúde pelo chip com nota, num clique" do
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    within("[role=dialog]") do
      within("[role=group][aria-label='Detalhes']") do
        assert_text "Planejamento"
        assert_text "Ana"
        assert_selector "button[aria-label^='Área:']"
      end
      click_on "Saúde: Sem status"
    end
    within("[data-slot=popover-content]") do
      fill_in "Nota curta (opcional)", with: "Fornecedor atrasou a API"
      shot "topo-chips-saude"
      click_on "Em risco"
    end
    assert_selector "[role=dialog] button[aria-label='Saúde: Em risco']"
    status = StatusUpdate.sole
    assert_equal [ "at_risk", "Fornecedor atrasou a API" ], [ status.health, status.note ]
    assert_equal "Fornecedor atrasou a API", @card.activity_logs.find_by!(what: "status.at_risk").to_value

    # As anteriores ficam no Histórico do card.
    card_menu "Histórico"
    within("aside[aria-label='Histórico']") { assert_text "Status: Em risco" }
  end

  test "escolhe a métrica no Resultado esperado e o vermelho só aparece ao tentar avançar" do
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    within("[role=dialog]") do
      assert_text "Faltam 2 itens para Executando"
      within("section[aria-label='Resultado esperado']") do
        assert_no_selector ".text-danger-2"
      end
      click_on "Ir pra Executando"
      assert_text "Para ir para Executando, falta: KPI, meta."
      within("section[aria-label='Resultado esperado']") do
        assert_selector "span.text-danger-2", text: "Métrica que move"
        click_on "Escolher métrica"
      end
    end
    within("[data-slot=popover-content]") do
      fill_in "Buscar métrica…", with: "perdidos"
      click_on "Pedidos perdidos por semana"
    end
    within("section[aria-label='Resultado esperado']") do
      assert_text "hoje 12 pedidos · alvo 2 pedidos"
      fill_in "Valor esperado", with: "3"
      find_field("Valor esperado").send_keys(:tab)
      assert_selector "span", text: "pedidos"
    end
    assert_text "Pronto para Executando."
    shot "resultado-esperado"
    assert_equal [ @metric ], @card.reload.card_metrics.map(&:metric)
    assert_equal "3", @card.goal
    assert @card.activity_logs.exists?(what: "metric.linked", to_value: "Pedidos perdidos por semana")
  end
end
