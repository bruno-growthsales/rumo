require "application_system_test_case"

class SystemSettingsTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one))
    @project.memberships.create!(user: users(:two), role: "leitor", accepted_at: Time.current)
    users(:two).update!(system_admin: true)
    Current.reset
  end

  test "admin do projeto não vê a aba Sistema" do
    sign_in users(:one)
    visit settings_path(@project, tab: "perfil")
    assert_link "Usuários"
    assert_no_link "Sistema"
  end

  test "admin do sistema configura o SMTP e envia o e-mail de teste" do
    sign_in users(:two)
    visit settings_path(@project, tab: "perfil")
    click_on "Sistema"
    assert_text "Configuração em uso: nenhuma, os e-mails não saem"

    fill_in "Servidor", with: "smtp.example.com"
    fill_in "Porta", with: "2525"
    fill_in "Usuário", with: "rumo"
    fill_in "Senha", with: "segredo-123"
    fill_in "Remetente", with: "Rumo <no-reply@example.com>"
    click_on "Salvar e-mail"
    assert_text "Configuração de e-mail salva"
    assert_text "Configuração em uso: salva aqui na interface"

    s = SmtpSetting.current
    assert_equal [ "smtp.example.com", 2525, "rumo", "segredo-123", "no-reply@example.com" ], [ s.address, s.port, s.username, s.password, Mail::Address.new(s.from_address).address ]
    assert_field "Senha", with: "", placeholder: "Deixe em branco para manter a senha salva"

    click_on "Enviar e-mail de teste"
    assert_text "E-mail de teste enviado para two@example.com"
  end
end
