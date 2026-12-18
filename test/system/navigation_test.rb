require "application_system_test_case"

# Menu principal com quatro entradas: a entrada ativa sai da tela aberta, as telas de cada
# entrada viram abas no cabeçalho da página e Configurações fica na engrenagem (só admin).
class NavigationTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
  end

  test "entrada principal, aba secundária e engrenagem" do
    sign_in users(:one)
    within("header nav[aria-label='Telas']") do
      assert_selector "a", count: 4
      assert_selector "a[aria-current=page]", text: "Trabalho"
    end
    within("nav[aria-label='Telas de Trabalho']") { click_on "Cronograma" }
    assert_current_path "/projects/#{@project.id}/cronograma"
    # A URL antiga continua valendo e a entrada certa fica marcada.
    assert_selector "header nav a[aria-current=true]", text: "Trabalho"
    assert_selector "nav[aria-label='Telas de Trabalho'] a[aria-current=page]", text: "Cronograma"

    click_on "Painel"
    assert_current_path "/projects/#{@project.id}/bi"
    within("nav[aria-label='Telas de Painel']") { click_on "Equipe" }
    assert_current_path "/projects/#{@project.id}/equipe"
    assert_selector "header nav a[aria-current=true]", text: "Painel"

    visit "/projects/#{@project.id}/medir"
    assert_selector "header nav a[aria-current=true]", text: "Meu trabalho"
    assert_selector "nav[aria-label='Telas de Meu trabalho'] a[aria-current=page]", text: "Medir"

    find("header a[aria-label='Configurações']").click
    assert_current_path "/projects/#{@project.id}/configuracoes"
    assert_selector "header a[aria-label='Configurações'][aria-current=page]"
    assert_no_selector "header nav[aria-label='Telas'] a[aria-current]"
  end

  test "quem não administra não vê a engrenagem" do
    sign_in users(:two)
    assert_selector "header nav[aria-label='Telas'] a", count: 4
    assert_no_selector "header a[aria-label='Configurações']"
  end
end
