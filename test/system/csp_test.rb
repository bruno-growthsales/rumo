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
end
