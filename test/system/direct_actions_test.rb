require "application_system_test_case"

# Ações diretas nas telas: Finalizar em Medir, título do card que abre o card em
# Fazer e Decidir, e a fila de pendências que começa só com o que é seu.
class DirectActionsTest < ApplicationSystemTestCase
  def measuring(project, **attrs)
    Current.session = users(:one).sessions.create!
    card = planned_card(project)
    card.update_columns(stage: Card.stages[:measuring], measure_start: Date.current - 30, measure_end: Date.current - 1, **attrs)
    Current.reset
    card
  end

  test "medir finaliza o card que já tem resultado" do
    card = measuring(build_project(admin: users(:one)), result_real: "1", hit: "hit")
    sign_in users(:one)
    visit "/projects/#{card.project_id}/medir"
    click_on "Finalizar Pedidos se perdem"
    assert_text "Movido pra Finalizado"
    assert card.reload.finished?
    assert_equal "measure", card.activity_logs.order(:seq).last.via
  end

  test "medir no modo trava não mostra Finalizar enquanto falta o resultado" do
    card = measuring(build_project(admin: users(:one)))
    sign_in users(:one)
    visit "/projects/#{card.project_id}/medir"
    assert_button "Registrar resultado de Pedidos se perdem"
    assert_no_button "Finalizar Pedidos se perdem"
  end

  test "medir no modo aviso pede a justificativa para finalizar sem resultado" do
    card = measuring(build_project(admin: users(:one), lock_mode: "warn"))
    sign_in users(:one)
    visit "/projects/#{card.project_id}/medir"
    click_on "Finalizar Pedidos se perdem"
    within("[role=dialog]") do
      assert_selector "h2", text: "Pular para Finalizado?"
      fill_in "Por que avançar assim?", with: "Projeto encerrado pela diretoria"
      click_on "Ir para Finalizado"
    end
    assert_text "Movido pra Finalizado"
    assert card.reload.finished?
    assert_equal "Projeto encerrado pela diretoria", card.activity_logs.find_by!(what: "stage.skip").to_value
  end

  test "colaborador sem participar não vê Finalizar" do
    card = measuring(build_project(admin: users(:one), colaborador: users(:two)), result_real: "1", hit: "hit")
    sign_in users(:two)
    visit "/projects/#{card.project_id}/medir"
    assert_text "Pedidos se perdem"
    assert_no_button "Finalizar Pedidos se perdem"
  end

  test "fazer: título do card abre o card e o nome da subtarefa abre a subtarefa" do
    project = build_project(admin: users(:one))
    Current.session = users(:one).sessions.create!
    planned_card(project).move_to!(2)
    Current.reset

    sign_in users(:one)
    visit "/projects/#{project.id}/fazer"
    click_on "Pedidos se perdem"
    within("[role=dialog]") { assert_selector "h2", text: "Pedidos se perdem" }
    assert_current_path(/card=/)
    find("body").send_keys(:escape)
    assert_no_selector "[role=dialog]"

    click_on "Canal único"
    within("[role=dialog]") do
      assert_selector "h2", text: "Canal único"
      within("nav[aria-label='Dentro de']") { assert_text "Pedidos se perdem" }
    end
  end

  test "decidir: título do card abre o card e o nome da ideia abre a ideia" do
    project = build_project(admin: users(:one))
    card = project.cards.create!(title: "Orçamentos demoram", area: project.areas.first)
    card.solutions.create!(title: "Modelo pronto de orçamento", impact: 8, confidence: 8, ease: 8)

    sign_in users(:one)
    visit "/projects/#{project.id}/decidir"
    click_on "Orçamentos demoram"
    within("[role=dialog]") { assert_selector "h2", text: "Orçamentos demoram" }
    find("body").send_keys(:escape)
    assert_no_selector "[role=dialog]"

    click_on "1. Modelo pronto de orçamento"
    within("[role=dialog]") { assert_selector "h2", text: "Editar ideia" }
  end

  test "fila começa em Minhas, alterna para Todas e lembra a escolha" do
    project = build_project(admin: users(:one), colaborador: users(:two))
    Current.session = users(:one).sessions.create!
    planned_card(project)
    mine = project.cards.create!(title: "Notas atrasam", impact: "Em dia", area: project.areas.first, owner: users(:two))
    mine.update_columns(stage: Card.stages[:planning])
    Current.reset

    sign_in users(:two)
    find("body").send_keys("p")
    within("[role=dialog]") do
      assert_text "1 de 1 · Plano incompleto"
      assert_selector "h2", text: "Notas atrasam"
      click_on "Todas"
      assert_text "1 de 2 · Plano pronto pra executar"
      assert_selector "h2", text: "Pedidos se perdem"
    end

    # Recarrega a página: a escolha vem do localStorage.
    visit current_path
    assert_text "Qual problema estamos resolvendo?"
    find("body").send_keys("p")
    within("[role=dialog]") do
      assert_text "1 de 2"
      click_on "Minhas"
      assert_text "1 de 1 · Plano incompleto"
    end
  end

  test "sem pendência sua, a fila avisa e oferece ver todas" do
    project = build_project(admin: users(:one), colaborador: users(:two))
    Current.session = users(:one).sessions.create!
    planned_card(project)
    Current.reset

    sign_in users(:two)
    find("body").send_keys("p")
    assert_text "Nenhuma pendência sua agora"
    assert_selector "[data-sonner-toast] button", text: "Ver todas"
    assert_no_selector "[role=dialog]"
  end
end
