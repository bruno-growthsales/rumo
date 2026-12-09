require "test_helper"

class SmtpSettingsControllerTest < ActionDispatch::IntegrationTest
  # Entrega que falha como um servidor SMTP fora do ar, com a senha vazando na mensagem.
  class RefusedDelivery
    def initialize(*) = nil
    def deliver!(_mail) = raise(Errno::ECONNREFUSED, "connect(2) for smtp.example.com port 587 (#{SmtpSetting.current&.password})")
  end
  ActionMailer::Base.add_delivery_method :refused, RefusedDelivery

  PARAMS = { address: "smtp.example.com", port: "587", username: "rumo", password: "segredo-123", authentication: "login", enable_starttls: "1", from_address: "Rumo <no-reply@example.com>" }.freeze

  setup do
    @project = build_project(admin: users(:one))
    users(:two).update!(system_admin: true)
    @project.memberships.create!(user: users(:two), role: "leitor", accepted_at: Time.current)
  end

  test "quem não é admin do sistema não salva, não remove e não testa, mesmo sendo admin do projeto" do
    sign_in_as users(:one)
    patch smtp_setting_path, params: PARAMS
    assert_equal I18n.t("flash.denied", locale: :"pt-BR"), flash[:alert]
    assert_nil SmtpSetting.current

    SmtpSetting.instance.update!(address: "smtp.example.com")
    delete smtp_setting_path
    assert SmtpSetting.current

    assert_no_emails { post test_smtp_setting_path }
    assert_equal I18n.t("flash.denied", locale: :"pt-BR"), flash[:alert]
  end

  test "admin do sistema salva; senha em branco mantém a salva" do
    sign_in_as users(:two)
    patch smtp_setting_path, params: PARAMS
    s = SmtpSetting.current
    assert_equal [ "smtp.example.com", 587, "rumo", "segredo-123", "login", true, users(:two) ], [ s.address, s.port, s.username, s.password, s.authentication, s.enable_starttls, s.updated_by ]
    assert_equal I18n.t("flash.smtp_saved", locale: :"pt-BR"), flash[:notice]

    patch smtp_setting_path, params: PARAMS.merge(port: "2525", password: "", enable_starttls: "0")
    s.reload
    assert_equal [ 2525, "segredo-123", false ], [ s.port, s.password, s.enable_starttls ]

    patch smtp_setting_path, params: PARAMS.merge(password: "", remove_password: "1")
    assert_nil s.reload.password
  end

  test "erro de validação volta para a tela" do
    sign_in_as users(:two)
    patch smtp_setting_path, params: PARAMS.merge(address: "", port: "99999")
    assert_nil SmtpSetting.current
    errors = session[:inertia_errors].with_indifferent_access
    assert_equal [ "Servidor não pode ficar em branco", "Porta deve ser menor ou igual a 65535" ], errors.values_at(:address, :port)
  end

  test "remover volta para as variáveis de ambiente" do
    SmtpSetting.instance.update!(address: "smtp.example.com")
    sign_in_as users(:two)
    delete smtp_setting_path
    assert_nil SmtpSetting.current
  end

  test "aba Sistema só para admin do sistema, e a senha nunca vai nas props" do
    SmtpSetting.instance.update!(address: "smtp.example.com", username: "rumo", password: "segredo-123")

    sign_in_as users(:one)
    get settings_path(@project, tab: "sistema")
    assert_equal "perfil", inertia_props["tab"]
    assert_equal false, inertia_props["systemAdmin"]
    assert_not inertia_props.key?("smtp")
    assert_not_includes response.body, "smtp.example.com"

    sign_out
    sign_in_as users(:two)
    get settings_path(@project, tab: "sistema")
    props = inertia_props
    assert_equal [ "sistema", true ], props.values_at("tab", "systemAdmin")
    assert_equal "interface", props.dig("smtp", "source")
    assert_equal [ "smtp.example.com", true ], props.dig("smtp", "setting").values_at("address", "passwordSet")
    assert_not props.dig("smtp", "setting").key?("password")
    assert_not_includes response.body, "segredo-123"
  end

  test "e-mail de teste sai na hora para quem pediu" do
    SmtpSetting.instance.update!(address: "smtp.example.com")
    sign_in_as users(:two)
    assert_emails(1) { post test_smtp_setting_path }
    assert_equal [ "two@example.com" ], ActionMailer::Base.deliveries.last.to
    assert_equal I18n.t("flash.smtp_test_sent", email: "two@example.com", locale: :"pt-BR"), flash[:notice]
  end

  test "falha no e-mail de teste mostra o erro sem a senha" do
    SmtpSetting.instance.update!(address: "smtp.example.com", username: "rumo", password: "segredo-123")
    sign_in_as users(:two)
    with_delivery_method(:refused) { post test_smtp_setting_path }
    assert_match "O e-mail de teste não foi enviado", flash[:alert]
    assert_match "Errno::ECONNREFUSED", flash[:alert]
    assert_match "smtp.example.com port 587", flash[:alert]
    assert_no_match "segredo-123", flash[:alert]
    assert_match "[FILTERED]", flash[:alert]
  end

  private
    def with_delivery_method(method)
      old = ActionMailer::Base.delivery_method
      ActionMailer::Base.delivery_method = method
      yield
    ensure
      ActionMailer::Base.delivery_method = old
    end
end
