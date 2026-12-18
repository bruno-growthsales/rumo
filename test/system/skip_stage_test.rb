require "application_system_test_case"

# Modo aviso: pular etapa pede justificativa, que aparece no histórico do card.
class SkipStageTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), lock_mode: "warn")
    @card = @project.cards.create!(title: "Orçamentos demoram", area: @project.areas.first)
  end

  test "pula etapa com justificativa" do
    sign_in users(:one)
    find_button("Mover Orçamentos demoram", visible: :all).send_keys(:enter)
    find("[role=menuitem]", text: "Mover para Executando").send_keys(:enter)
    within("[role=dialog]") do
      assert_selector "h2", text: "Pular para Executando?"
      assert_text "impacto desejado"
      assert_button "Ir para Executando", disabled: true
      fill_in "Por que avançar assim?", with: "Cliente pediu pra ontem"
      click_on "Ir para Executando"
    end
    assert_text "Movido pra Executando"
    assert @card.reload.executing?
    assert_equal "Cliente pediu pra ontem", @card.activity_logs.find_by!(what: "stage.skip").to_value

    within("section[aria-label='Executando']") { click_on "Orçamentos demoram" }
    card_menu "Histórico"
    assert_text "Etapa pulada"
    assert_text "Cliente pediu pra ontem"
  end
end
