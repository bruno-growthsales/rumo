require "application_system_test_case"

class ProfileTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one))
    Current.reset
  end

  test "senha atual só aparece ao trocar e-mail ou senha" do
    sign_in users(:one)
    visit settings_path(@project, tab: "perfil")

    fill_in "Cargo", with: "Gerente"
    assert_no_field "Senha atual"
    click_on "Salvar perfil"
    assert_text "Perfil salvo"
    assert_equal "Gerente", users(:one).reload.job

    fill_in "E-mail", with: "ana@novo.com"
    assert_field "Senha atual"
    fill_in "Senha atual", with: "errada"
    click_on "Salvar perfil"
    assert_text "Senha atual não confere"
    assert_equal "one@example.com", users(:one).reload.email_address

    fill_in "Senha atual", with: "password"
    click_on "Salvar perfil"
    assert_text "Perfil salvo"
    assert_equal "ana@novo.com", users(:one).reload.email_address
    assert_no_field "Senha atual"
  end
end
