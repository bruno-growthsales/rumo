require "application_system_test_case"

class UndoTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    @solution = @card.solutions.first
    @solution.steps.create!(title: "Configurar o canal", assignee_ids: [ users(:two).id ])
    Current.reset
  end

  test "cancela pela janela com motivo e desfaz pelo aviso" do
    sign_in users(:one)
    within("section[aria-label='Planejamento']") { click_on "Pedidos se perdem" }
    assert_text "Pronto para Executando."
    card_menu "Cancelar card"

    within("[role=dialog]", text: "Cancelar este card?") do
      assert_button "Confirmar cancelamento", disabled: true
      fill_in "Motivo do cancelamento", with: "Sem verba este ano"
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

  test "remove a solução e desfaz pelo aviso, com passos e responsáveis" do
    sign_in users(:one)
    within("section[aria-label='Planejamento']") { click_on "Pedidos se perdem" }
    assert_text "Pronto para Executando."
    within("[role=dialog]") { click_on "Canal único" }
    within("[role=dialog]", text: "Editar solução") do
      click_on "Remover"
      click_on "Confirmar remoção"
    end
    assert_text "Solução removida"
    assert @solution.reload.discarded?

    undo
    assert_text "Solução restaurada"
    assert_not @solution.reload.discarded?
    assert_equal [ users(:two) ], @solution.steps.sole.assignees
    assert_equal %w[solution.removed solution.restored], @card.activity_logs.order(:seq).last(2).map(&:what)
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
