require "application_system_test_case"

# Seletor "Priorização" do projeto e o formulário da ideia em cada método.
class PrioritizationTest < ApplicationSystemTestCase
  # Telas para conferir o visual (fora do repositório); sem a variável, não grava nada.
  SHOTS = ENV["PRIO_SHOTS"]

  setup do
    @project = build_project(admin: users(:one))
    @card = @project.cards.create!(title: "Orçamentos demoram", impact: "Responder no mesmo dia", area: @project.areas.first)
    @idea = @card.solutions.create!(title: "Modelo pronto", impact: 8, confidence: 7, ease: 4)
    Current.reset
  end

  def shot(name) = SHOTS && page.save_screenshot(File.join(SHOTS, name))

  test "administrador troca o método no projeto e a troca vai para o histórico" do
    sign_in users(:one)
    visit settings_path(@project, tab: "projeto")
    select "RICE", from: "Priorização"
    shot "prioritizacao-seletor.png"
    click_on "Salvar"
    assert_text "Salvo"
    assert_equal "rice", @project.reload.prioritization

    visit settings_path(@project, tab: "historico")
    assert_text "Priorização do projeto"
    assert_text "ICE → RICE"
  end

  test "RICE: a ideia pede alcance e esforço e mostra a nota" do
    @project.update!(prioritization: "rice")
    sign_in users(:one)
    visit project_path(@project)
    click_on "Modelo pronto"
    within("[role=dialog]") do
      assert_text "Nota RICE"
      fill_in "Alcance", with: "500"
      fill_in "Esforço", with: "2"
      assert_text "1.400"
      shot "prioritizacao-ideia-rice.png"
      click_on "Salvar"
    end
    assert_no_selector "[role=dialog]"
    assert_equal [ 500, 2 ], @idea.reload.then { [ it.reach, it.effort.to_i ] }
    assert_equal "500·8·7·2", @card.activity_logs.find_by!(what: "solution.rice").to_value
  end

  test "Impacto × Esforço: o quadrante aparece no formulário e no card" do
    @project.update!(prioritization: "matrix")
    sign_in users(:one)
    visit project_path(@project)
    assert_text "Grande aposta"
    click_on "Modelo pronto"
    within("[role=dialog]") do
      assert_no_text "Confiança"
      assert_selector "[data-testid=matrix]"
      assert_selector "[data-testid=matrix] [role=img][aria-label='Grande aposta']"
      shot "prioritizacao-ideia-matriz.png"
    end
  end

  test "WSJF: valor para o negócio, urgência, redução de risco e tamanho dão a nota" do
    @project.update!(prioritization: "wsjf")
    sign_in users(:one)
    visit project_path(@project)
    click_on "Modelo pronto"
    within("[role=dialog]") do
      assert_text "Nota WSJF"
      assert_text "Valor para o negócio"
      assert_no_text "Confiança"
      sliders = all("[role=slider]")
      6.times { sliders[1].send_keys(:right) }
      3.times { sliders[2].send_keys(:right) }
      fill_in "Tamanho do trabalho", with: "2"
      assert_text "8,5"
      shot "prioritizacao-ideia-wsjf.png"
      click_on "Salvar"
    end
    assert_no_selector "[role=dialog]"
    assert_equal [ 6, 3, 2 ], @idea.reload.then { [ it.urgency, it.risk_reduction, it.effort.to_i ] }
    assert_equal "8·6·3·2", @card.activity_logs.find_by!(what: "solution.wsjf").to_value
  end

  test "MoSCoW: a ideia escolhe a categoria e o selo aparece na ideia e no card" do
    @project.update!(prioritization: "moscow")
    @idea.update!(moscow: "could")
    sheet = @card.solutions.create!(title: "Planilha de preços", moscow: "should", position: 1)
    @card.solutions.create!(title: "Robô de respostas", moscow: "wont", position: 2)
    sign_in users(:one)
    visit project_path(@project)
    assert_selector "[data-testid=category-tag]", text: "Importante"
    click_on "Planilha de preços"
    within("[role=dialog]") do
      assert_text "Categoria MoSCoW"
      assert_no_text "Confiança"
      find("[role=radio]", text: "Obrigatório").click
      assert_selector "[role=radio][aria-checked=true]", text: "Obrigatório"
      click_on "Salvar"
    end
    assert_no_selector "[role=dialog]"
    assert_equal "must", sheet.reload.moscow
    log = @card.activity_logs.find_by!(what: "solution.moscow")
    assert_equal [ "should", "must" ], [ log.from_value, log.to_value ]
    assert_selector "[data-testid=category-tag]", text: "Obrigatório"
    shot "prioritizacao-moscow-quadro.png"

    click_on "Orçamentos demoram"
    assert_selector "[data-testid=category-tag]", text: "Agora não"
    shot "prioritizacao-moscow-ideias.png"
  end

  test "o card mostra todos os métodos: admin troca o do projeto e desliga a nota só neste card" do
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    within("[role=dialog]") { find("button[aria-label='Priorização']").click }
    within("[role=listbox]") do
      [ "Desligada", "ICE", "RICE", "Impacto × Esforço", "WSJF", "MoSCoW" ].each { assert_selector "[role=option]", text: it }
      assert_text "Vale para todas as ideias do projeto."
      find("[role=option]", text: "WSJF").click
    end
    assert_selector "[role=dialog] button[aria-label='Priorização']", text: "WSJF"
    assert_equal "wsjf", @project.reload.prioritization
    shot "prioridade-no-card.png"

    within("[role=dialog]") { find("button[aria-label='Priorização']").click }
    find("[role=option]", text: "Sem nota").click
    assert_selector "[role=dialog] button[aria-label='Priorização']", text: "Desligada"
    assert_equal false, @card.reload.ice_enabled
  end
end
