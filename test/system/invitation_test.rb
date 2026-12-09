require "application_system_test_case"

class InvitationTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one))
    Current.reset
  end

  test "administrador convida quem já tem conta; a pessoa entra, aceita e cai no quadro" do
    sign_in users(:one)
    visit settings_path(@project, tab: "usuarios")
    fill_in "E-mail", with: "two@example.com"
    click_on "Convidar"
    assert_text "two@example.com foi convidado para o projeto"
    within("section[aria-labelledby=pendentes-titulo]") do
      assert_text "two@example.com"
      assert_no_text "Caio Lima"
    end

    # Sem projeto aceito, a pessoa cai na tela de novo projeto, que mostra o convite
    Capybara.using_session(:caio) do
      pt_br
      visit new_session_path
      fill_in "email_address", with: "two@example.com"
      fill_in "password", with: "password"
      click_on "Entrar"
      assert_text "Convites para você"
      assert_text "Ana Souza convidou você para Teste."
      click_on "Aceitar convite para Teste"
      assert_text "Agora você faz parte de Teste"
      assert_text "Qual problema estamos resolvendo?"
      assert_current_path project_path(@project)
      assert_no_text "Convites para você"
    end
  end
end
