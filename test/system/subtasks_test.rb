require "application_system_test_case"

# Subtarefas (cards filhos) criadas na hora (Enter) e vistos no card, na lista e no quadro.
class SubtasksTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), lock_mode: "free")
    @card = @project.cards.create!(title: "Lançar app", area: @project.areas.first)
  end

  test "cria subtarefa com Enter e vê na lista recuado sob o pai" do
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    within("[role=dialog]") do
      find("input[aria-label='Nova subtarefa']").fill_in(with: "Tela de login\n")
      within("section[aria-label='Subtarefas']") { assert_text "Tela de login" }
      assert_field "Nova subtarefa", with: ""
      assert_text "0 de 1 concluídos"
    end
    child = @card.children.sole
    assert_equal [ "Tela de login", @project.id ], [ child.title, child.project_id ]

    # Quadro: só a raiz, com o contador de filhos; o interruptor mostra os filhos.
    find("[role=dialog] button[aria-label='Fechar']").click
    assert_no_selector "[role=dialog]"
    within("section[aria-label='Ideia']") do
      assert_text "Lançar app"
      assert_no_text "Tela de login"
    end
    find("label", text: "Mostrar subtarefas").click
    within("section[aria-label='Ideia']") { assert_text "Tela de login" }

    click_on "Lista"
    assert_selector "button", text: "Tela de login"
    click_on "Recolher", match: :first
    assert_no_selector "button", text: "Tela de login"
  end

  test "passo criado com Enter e marcado fora da execução" do
    sol = @card.solutions.create!(title: "Página nova", in_use: true)
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    within("[role=dialog]") do
      click_on "Adicionar passo"
      find("input[aria-label='Novo passo em Página nova']").fill_in(with: "Escrever textos\n")
      assert_selector "[data-testid=step-row]", text: "Escrever textos"
      find("button[role=checkbox][aria-label='Concluir Escrever textos']").click
    end
    assert_predicate sol.reload.steps.sole.reload, :done?
  end
end
