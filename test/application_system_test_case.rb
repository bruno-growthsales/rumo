require "test_helper"
require "capybara/cuprite"

# Testes de navegador com Chrome headless (Cuprite). Usam o mesmo Postgres de
# desenvolvimento (container rumo-db-1), banco rumo_test.
Capybara.enable_aria_label = true
Capybara.enable_aria_role = true

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # Na CI o Chrome às vezes leva mais de 20s pra abrir com os testes em
  # paralelo; o limite maior só pesa quando ele trava de vez.
  driven_by :cuprite, screen_size: [ 1400, 900 ], options: { headless: %w[0 false].exclude?(ENV["HEADLESS"]), process_timeout: ENV["CI"] ? 60 : 20, timeout: 10, browser_options: { "no-sandbox" => nil } }

  # O idioma sem login vem do navegador. Fixa pt-BR para o teste não depender
  # do Chrome da máquina (na CI ele vem em inglês). Vale para a sessão atual:
  # quem abre outra com using_session chama de novo (sign_in já chama).
  setup { pt_br }

  def pt_br = page.driver.current_page.headers.add("Accept-Language" => "pt-BR")

  def sign_in(user, password: "password")
    pt_br
    visit new_session_path
    fill_in "email_address", with: user.email_address
    fill_in "password", with: password
    click_on I18n.t("auth.login", default: "Entrar")
    assert_no_current_path new_session_path
    assert_selector "header nav a[aria-current=page]"
  end
end
