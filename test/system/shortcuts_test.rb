require "application_system_test_case"

# Tecla ? mostra os atalhos; as teclas 1 a 4 seguem as entradas do menu principal.
class ShortcutsTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one))
  end

  test "? abre a lista de atalhos e a tecla leva à entrada do menu" do
    sign_in users(:one)
    find("body").send_keys("?")
    within("[role=dialog]") do
      assert_text "Atalhos de teclado"
      assert_selector "div", text: /Ir para Metas\s*1/
      assert_selector "div", text: /Ir para Meu trabalho\s*3/
      assert_selector "div", text: /Ir para Painel\s*4/
    end
    find("body").send_keys(:escape)
    assert_no_selector "[role=dialog]"
    find("body").send_keys("3")
    assert_current_path "/projects/#{@project.id}/fazer"
    find("body").send_keys("4")
    assert_current_path "/projects/#{@project.id}/bi"
    find("body").send_keys("2")
    assert_current_path "/projects/#{@project.id}"
  end

  test "sem ICE a aba Decidir some de Meu trabalho" do
    @project.update!(prioritization: "none")
    sign_in users(:one)
    find("body").send_keys("3")
    assert_current_path "/projects/#{@project.id}/fazer"
    within("nav[aria-label='Telas de Meu trabalho']") do
      assert_link "Fazer"
      assert_link "Medir"
      assert_no_link "Decidir"
    end
  end
end
