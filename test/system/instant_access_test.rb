require "application_system_test_case"

# Com o e-mail desligado: acesso na hora com senha provisória, e a pessoa entra com ela.
class InstantAccessSystemTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one))
    users(:one).update!(instant_invite: true)
    Current.reset
  end

  test "administrador com a permissão dá acesso e a pessoa entra com a senha provisória" do
    sign_in users(:one)
    visit settings_path(@project, tab: "usuarios")
    fill_in "E-mail", with: "nova@example.com"
    click_on "Dar acesso"
    assert_text "Acesso de nova@example.com criado"
    password = find_field("Senha provisória").value

    Capybara.using_session(:nova) do
      pt_br
      visit new_session_path
      fill_in "email_address", with: "nova@example.com"
      fill_in "password", with: password
      click_on "Entrar"
      assert_current_path project_path(@project)
    end
  end

  test "sem a permissão, a opção não aparece" do
    users(:one).update!(instant_invite: false)
    sign_in users(:one)
    visit settings_path(@project, tab: "usuarios")
    assert_no_text "senha provisória"
    assert_button "Convidar"
  end
end
