require "test_helper"

# Telas públicas: cadastro desligável (ALLOW_SIGNUP) e Cloudflare Turnstile.
# Nenhuma chamada real à Cloudflare: o verificador é trocado por um falso.
class PublicAuthProtectionTest < ActionDispatch::IntegrationTest
  # Chaves de teste documentadas pela Cloudflare (sempre passam no widget).
  SITE_KEY = "1x00000000000000000000AA".freeze
  SECRET = "1x0000000000000000000000000000000AA".freeze

  teardown do
    %w[ALLOW_SIGNUP TURNSTILE_SITE_KEY TURNSTILE_SECRET_KEY].each { ENV.delete(_1) }
    Turnstile.verifier = ->(token) { Turnstile.siteverify(token) }
  end

  test "cadastro fechado: sem tela, sem conta nova e sem o link no login" do
    ENV["ALLOW_SIGNUP"] = "false"
    get new_registration_path
    assert_redirected_to new_session_path
    assert_no_difference -> { User.count } do
      post registration_path, params: { name: "Intrusa", email_address: "intrusa@example.com", password: "senha-forte-123" }
    end
    get new_session_path
    assert_equal false, inertia_props["signupOpen"]
  end

  test "cadastro fechado não impede convite nem a definição de senha pelo convite" do
    ENV["ALLOW_SIGNUP"] = "false"
    project = build_project(admin: users(:one))
    sign_in_as users(:one)
    assert_difference -> { User.count } => 1 do
      post project_memberships_path(project), params: { email: "convidada@example.com", name: "Convidada" }
    end
    delete session_path
    user = User.find_by!(email_address: "convidada@example.com")
    put password_path(user.generate_token_for(:invitation)), params: { password: "senha-forte-123", password_confirmation: "senha-forte-123" }
    assert_redirected_to new_session_path
    post session_path, params: { email_address: user.email_address, password: "senha-forte-123" }
    assert cookies[:session_id].present?
  end

  test "cadastro aberto por padrão" do
    get new_registration_path
    assert_response :success
    get new_session_path
    assert_equal true, inertia_props["signupOpen"]
  end

  test "com Turnstile ligado, login sem token é recusado mesmo com a senha certa" do
    turnstile_on { flunk "não deve chamar a Cloudflare sem token" }
    post session_path, params: { email_address: users(:one).email_address, password: "password" }
    assert_redirected_to new_session_path
    assert_equal I18n.t("flash.turnstile_failed", locale: :"pt-BR"), flash[:alert]
    assert_nil cookies[:session_id].presence
  end

  test "com Turnstile ligado, token recusado pela Cloudflare barra login, cadastro e esqueci a senha" do
    turnstile_on { false }
    post session_path, params: { email_address: users(:one).email_address, password: "password", Turnstile::FIELD => "tok" }
    assert_nil cookies[:session_id].presence
    assert_no_difference -> { User.count } do
      post registration_path, params: { name: "Bot", email_address: "bot@example.com", password: "senha-forte-123", Turnstile::FIELD => "tok" }
    end
    post passwords_path, params: { email_address: users(:one).email_address, Turnstile::FIELD => "tok" }
    assert_redirected_to new_password_path
    assert_no_enqueued_emails
  end

  test "com Turnstile ligado e token aceito, o login segue e a tela recebe a chave pública" do
    seen = nil
    turnstile_on { |token| seen = token; true }
    get new_session_path
    assert_equal SITE_KEY, inertia_props["turnstileSiteKey"]
    post session_path, params: { email_address: users(:one).email_address, password: "password", Turnstile::FIELD => "tok-ok" }
    assert_equal "tok-ok", seen
    assert cookies[:session_id].present?
  end

  test "o limite de tentativas continua antes do Turnstile" do
    [ SessionsController, RegistrationsController, PasswordsController ].each do |controller|
      files = controller._process_action_callbacks.map { |c| c.filter.respond_to?(:source_location) ? c.filter.source_location&.first.to_s : "" }
      rate = files.index { _1.include?("rate_limiting") }
      turnstile = files.index { _1.include?("turnstile_protection") }
      assert rate && turnstile && rate < turnstile, "#{controller}: rate_limit precisa vir antes do Turnstile"
    end
  end

  test "a CSP libera o script e o iframe da Cloudflare" do
    get new_session_path
    csp = response.headers["Content-Security-Policy"]
    assert_match %r{script-src [^;]*https://challenges\.cloudflare\.com}, csp
    assert_match %r{frame-src https://challenges\.cloudflare\.com}, csp
  end

  private
    def turnstile_on(&verifier)
      ENV["TURNSTILE_SITE_KEY"] = SITE_KEY
      ENV["TURNSTILE_SECRET_KEY"] = SECRET
      Turnstile.verifier = verifier
    end
end
