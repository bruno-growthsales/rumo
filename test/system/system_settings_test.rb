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

  test "admin do sistema salva a chave de IA, que não volta para a tela, e depois remove" do
    Ai.config = nil
    key = "sk-ant-segredo-0123456789"
    sign_in users(:two)
    visit settings_path(@project, tab: "sistema")
    assert_text "Inteligência artificial"
    assert_button "Testar conexão", disabled: true unless Ai.available?

    fill_in "Chave da Anthropic", with: key
    fill_in "Modelo para raciocínio", with: "claude-opus-x"
    click_on "Salvar IA"
    assert_text "Configuração de IA salva"
    within("[data-testid=ai-source]") { assert_text "salva aqui na interface" }
    assert_selector "[data-testid=ai-key-anthropic]", text: "Configurada · atualizada em"
    assert_field "Chave da Anthropic", with: "", placeholder: "Deixe em branco para manter a chave salva"
    assert_not_includes page.html, key
    assert_equal [ key, "claude-opus-x", users(:two) ], AiSetting.current.then { [ it.anthropic_api_key, it.model_smart, it.updated_by ] }

    # Salvar de novo com o campo vazio mantém a chave.
    click_on "Salvar IA"
    assert_text "Configuração de IA salva"
    assert_equal key, AiSetting.current.reload.anthropic_api_key

    click_on "Testar conexão"
    assert_text "Conexão com o provedor de IA funcionando"

    click_on "Remover chave"
    within("[role=dialog]") { click_on "Remover chave" }
    assert_text "Chave removida"
    assert_no_selector "[data-testid=ai-key-anthropic]", text: "Configurada"
    assert_nil AiSetting.current.reload.anthropic_api_key
  end
end
