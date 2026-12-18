require "application_system_test_case"

class ProfileTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one))
    Current.reset
  end

  test "trocar o e-mail pede a senha atual só quando o e-mail muda" do
    sign_in users(:one)
    visit settings_path(@project, tab: "perfil")

    fill_in "Cargo", with: "Gerente"
    assert_no_selector "#p-email-current"
    click_on "Salvar perfil"
    assert_text "Perfil salvo"
    assert_equal "Gerente", users(:one).reload.job

    fill_in "E-mail", with: "ana@novo.com"
    find("#p-email-current").fill_in with: "errada"
    click_on "Salvar perfil"
    assert_text "Senha atual não confere"
    assert_equal "one@example.com", users(:one).reload.email_address

    find("#p-email-current").fill_in with: "password"
    click_on "Salvar perfil"
    assert_text "Perfil salvo"
    assert_equal "ana@novo.com", users(:one).reload.email_address
    assert_no_selector "#p-email-current"
  end

  test "trocar a senha pede a atual e a confirmação" do
    sign_in users(:one)
    visit settings_path(@project, tab: "perfil")

    fill_in "p-current", with: "password"
    fill_in "Nova senha", with: "nova-senha-123"
    fill_in "Confirmar nova senha", with: "outra-senha-123"
    click_on "Alterar senha"
    assert_selector "p.text-danger-2"
    assert users(:one).reload.authenticate("password")

    fill_in "p-current", with: "password"
    fill_in "Nova senha", with: "nova-senha-123"
    fill_in "Confirmar nova senha", with: "nova-senha-123"
    click_on "Alterar senha"
    assert_text "Perfil salvo"
    assert users(:one).reload.authenticate("nova-senha-123")
  end

  test "envia e remove a foto de perfil" do
    sign_in users(:one)
    visit settings_path(@project, tab: "perfil")

    find("input[type=file]", visible: false).attach_file(file_fixture("avatar.png"), make_visible: true)
    assert_text "Foto salva"
    assert_selector "header img[src^='/avatars/']"

    click_on "Remover foto"
    assert_text "Foto removida"
    assert_no_selector "header img"
  end

  test "iniciais do avatar e área da pessoa no projeto" do
    sign_in users(:one)
    visit settings_path(@project, tab: "perfil")

    fill_in "Iniciais do avatar", with: "xyz"
    click_on "Salvar perfil"
    assert_text "Perfil salvo"
    assert_equal "XYZ", users(:one).reload.initials
    assert_selector "header button[aria-label^='XYZ,']"

    area = @project.areas.first
    find("#p-area").click
    find("[role=option]", text: area.name).click
    assert_text "Salvo"
    assert_equal area, users(:one).memberships.find_by!(project: @project).area
  end

  test "token de agente é marcado na criação e aparece na lista" do
    sign_in users(:one)
    visit settings_path(@project, tab: "perfil")

    fill_in "mcp-name", with: "Rotina semanal"
    find("#mcp-agent").click
    click_on "Criar token"
    assert_text "Seu token novo"
    assert ApiToken.find_by!(name: "Rotina semanal").agent?
    within("li", text: "Rotina semanal") { assert_text "Agente" }

    fill_in "mcp-name", with: "Notebook"
    click_on "Criar token"
    assert_selector "li", text: "Notebook"
    assert_not ApiToken.find_by!(name: "Notebook").agent?
  end
end
