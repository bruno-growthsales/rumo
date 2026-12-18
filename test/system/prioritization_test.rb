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
end
