require "application_system_test_case"

# Cards filhos criados na hora (Enter) e vistos no card, na lista e no quadro.
class SubtasksTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), lock_mode: "free")
    @card = @project.cards.create!(title: "Lançar app", area: @project.areas.first)
  end

  test "cria card filho com Enter e vê na lista recuado sob o pai" do
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    within("[role=dialog]") do
      find("input[aria-label='Novo card filho']").fill_in(with: "Tela de login\n")
      within("section[aria-label='Cards filhos']") { assert_text "Tela de login" }
      assert_field "Novo card filho", with: ""
      assert_text "0 de 1 finalizados"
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
    find("label", text: "Mostrar cards filhos").click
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
      assert_selector "label", text: "Escrever textos"
      find("label", text: "Escrever textos").click
    end
    assert_predicate sol.reload.steps.sole.reload, :done?
  end
end
