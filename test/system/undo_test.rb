require "application_system_test_case"

class UndoTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    # Ideia ainda não usada, com responsável (a usada virou subtarefa).
    @solution = @card.add_solution!(title: "Planilha compartilhada", impact: 5, confidence: 6, ease: 9, assignee_ids: [ users(:two).id ])
    Current.reset
  end

  test "cancela pela janela com motivo e desfaz pelo aviso" do
    sign_in users(:one)
    within("section[aria-label='Planejamento']") { click_on "Pedidos se perdem" }
    assert_text "Pronto para Executando."
    card_menu "Cancelar card"
    # Digita assim que a janela abre (o campo já vem focado) e de novo depois da saída do
    # menu ⋯: era quando o foco voltava ao campo selecionando o texto, e o resto apagava o
    # começo ("ste ano" no lugar de "Sem verba este ano").
    page.driver.browser.keyboard.type("Sem verba")
    sleep 0.4
    page.driver.browser.keyboard.type(" este ano")

    within("[role=dialog]", text: "Cancelar este card?") do
      assert_field "Motivo do cancelamento", with: "Sem verba este ano"
      click_on "Confirmar cancelamento"
    end
    assert_text "Card cancelado"
    assert_no_selector "[role=dialog]"
    assert @card.reload.canceled?
    assert_equal "Sem verba este ano", @card.cancel_reason

    undo(closed: true)
    assert_text "Card de volta em Planejamento"
    assert @card.reload.planning?
  end

  test "remove a ideia sem confirmação e desfaz pelo aviso, com notas, posição e responsáveis" do
    keys = %w[impact confidence ease position evidence]
    before = @solution.reload.attributes.slice(*keys)
    sign_in users(:one)
    within("section[aria-label='Planejamento']") { click_on "Pedidos se perdem" }
    assert_text "Pronto para Executando."
    within("[role=dialog]") { find("button span", exact_text: "Planilha compartilhada").click }
    within("[role=dialog]", text: "Editar ideia") { click_on "Remover" }
    assert_text "Ideia removida"
    assert_no_selector "[role=dialog]", text: "Editar ideia"
    assert_no_text "Confirmar remoção"
    within("[role=dialog]") { assert_no_selector "button span", exact_text: "Planilha compartilhada" }
    assert @solution.reload.discarded?

    undo
    assert_text "Ideia restaurada"
    within("[role=dialog]") { assert_selector "button span", exact_text: "Planilha compartilhada" }
    assert_not @solution.reload.discarded?
    assert_equal before, @solution.attributes.slice(*keys)
    assert_equal [ users(:two) ], @solution.assignees
    assert_equal %w[idea.removed idea.restored], @card.activity_logs.order(:seq).last(2).map(&:what)
    assert @project.activity_intact?
  end

  private
    # Clica em "Desfazer" quando o aviso terminou de entrar. Se o painel ia fechar,
    # espera a camada escura dele sumir: ainda saindo, ela pega o clique.
    # data-mounted só marca o início da subida (transição de 400 ms) e o Ferrum
    # confere se o botão parou com fotos a 10 ms, menos que um quadro: com a CI
    # lenta, o clique saía no meio da subida e caía abaixo do botão.
    def undo(closed: false)
      assert_no_selector "[data-slot=sheet-overlay], [data-slot=dialog-overlay]" if closed
      button = find("[data-sonner-toast][data-mounted='true'] button", text: "Desfazer")
      button.synchronize do
        moving = button.evaluate_script("this.closest('[data-sonner-toaster]').getAnimations({ subtree: true }).length > 0")
        raise Capybara::ExpectationNotMet, "aviso ainda entrando" if moving
      end
      button.click
    end
end
