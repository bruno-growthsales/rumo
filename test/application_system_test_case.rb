require "test_helper"
require "capybara/cuprite"

# Testes de navegador com Chrome headless (Cuprite). Usam o mesmo Postgres de
# desenvolvimento (container rumo-db-1), banco rumo_test.
Capybara.enable_aria_label = true
Capybara.enable_aria_role = true

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # Na CI o Chrome às vezes leva mais de 20s pra abrir com os testes em
  # paralelo; o limite maior só pesa quando ele trava de vez.
  # Cada processo abre um Chrome: com um por núcleo a memória acaba e os testes
  # estouram o tempo de espera. Até 3; PARALLEL_WORKERS ainda muda o número.
  parallelize(workers: [ Etc.nprocessors, 3 ].min)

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
    # O login é o primeiro pedido pesado de cada teste; com a máquina carregada passa dos 10s.
    assert_no_current_path new_session_path, wait: 20
    assert_selector "header nav a[aria-current]"
  end

  # Espera a gaveta do card abrir e parar de deslizar: botões vizinhos (⋯ e Fechar,
  # play e chip de tempo) ficam lado a lado e um clique no meio da animação acerta o errado.
  def card_drawer_settled
    assert_selector "[role=dialog][data-state=open]"
    page.document.synchronize { raise Capybara::ExpectationNotMet, "painel animando" if page.evaluate_script("document.getAnimations().some((a) => a.playState === 'running')") }
  end

  # Item do menu ⋯ do card.
  def card_menu(item)
    card_drawer_settled
    within("[role=dialog]") { click_on "Mais ações" }
    find("[role=menuitem]", text: item).click
  end
end
