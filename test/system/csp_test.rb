require "application_system_test_case"

# A CSP é aplicada de verdade: o quadro precisa abrir sem nenhuma violação.
class CspTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    Current.session = users(:one).sessions.create!
    planned_card(@project)
    Current.reset
    # Registra violações antes de qualquer script da página rodar.
    page.driver.current_page.evaluate_on_new_document(<<~JS)
      window.__csp = [];
      document.addEventListener("securitypolicyviolation", (e) => window.__csp.push(`${e.violatedDirective} ${e.blockedURI}`));
    JS
  end

  test "quadro e gaveta do card abrem sem violar a CSP" do
    sign_in users(:one)
    assert_text "Qual problema estamos resolvendo?"
    within("section[aria-label='Planejamento']") { click_on "Pedidos se perdem" }
    assert_text "Pronto para Executando."
    click_on "Mover para Executando"
    assert_text "Movido pra Executando"
    assert_equal [], page.evaluate_script("window.__csp")
  end

  test "login, cadastro e esqueci a senha com o Turnstile da Cloudflare não violam a CSP" do
    # Chave de teste da Cloudflare: o widget carrega de verdade no navegador e
    # passa sozinho; no servidor o verificador é falso (sem chamada externa).
    ENV["TURNSTILE_SITE_KEY"] = "1x00000000000000000000AA"
    ENV["TURNSTILE_SECRET_KEY"] = "1x0000000000000000000000000000000AA"
    Turnstile.verifier = ->(token) { token.present? }

    # O desafio fica num shadow DOM fechado; o sinal de que carregou e passou é
    # o token de teste no campo escondido que vai junto com o formulário.
    [ new_registration_path, new_password_path, new_session_path ].each do |path|
      visit path
      assert_selector "[data-turnstile] input[name='cf-turnstile-response'][value='XXXX.DUMMY.TOKEN.XXXX']", visible: :all, wait: 15
    end
    fill_in "email_address", with: users(:one).email_address
    fill_in "password", with: "password"
    click_on "Entrar"
    assert_selector "header nav a[aria-current=page]"
    assert_equal [], page.evaluate_script("window.__csp")
  ensure
    ENV.delete("TURNSTILE_SITE_KEY")
    ENV.delete("TURNSTILE_SECRET_KEY")
    Turnstile.verifier = ->(token) { Turnstile.siteverify(token) }
  end
end
