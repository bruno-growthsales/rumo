require "application_system_test_case"

# Tecla ? mostra os atalhos; as teclas numéricas seguem as abas visíveis.
class ShortcutsTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one))
  end

  test "? abre a lista de atalhos e a tecla leva à tela" do
    sign_in users(:one)
    find("body").send_keys("?")
    within("[role=dialog]") do
      assert_text "Atalhos de teclado"
      assert_selector "div", text: /Ir para Decidir\s*2/
      assert_text "Ir para Metas"
    end
    find("body").send_keys(:escape)
    assert_no_selector "[role=dialog]"
    find("body").send_keys("2")
    assert_current_path "/projects/#{@project.id}/decidir"
  end

  test "sem ICE a aba Decidir some e a tecla 2 vai para Fazer" do
    @project.update!(ice_enabled: false)
    sign_in users(:one)
    find("body").send_keys("?")
    within("[role=dialog]") do
      assert_no_text "Ir para Decidir"
      assert_selector "div", text: /Ir para Fazer\s*2/
    end
    find("body").send_keys(:escape)
    assert_no_selector "[role=dialog]"
    find("body").send_keys("2")
    assert_current_path "/projects/#{@project.id}/fazer"
  end
end
