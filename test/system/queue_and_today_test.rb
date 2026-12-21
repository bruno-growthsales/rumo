require "application_system_test_case"

# Fila "Resolver pendências" pelo botão da tela (contador, Pular, Próxima, j/k e setas),
# abertura rápida pela tecla o e a agenda de Hoje no Fazer.
class QueueAndTodayTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one))
    @area = @project.areas.first
  end

  # Card em Planejamento com a solução em uso; kpi: nil deixa o plano incompleto.
  def planned(title, idea, ice: [ 9, 8, 7 ], kpi: "Pedidos perdidos", due: Date.current + 5)
    as(users(:one))
    card = @project.cards.create!(title:, impact: "Nenhum perdido", area: @area)
    sol = card.solutions.create!(title: idea, impact: ice[0], confidence: ice[1], ease: ice[2])
    card.move_to!(1)
    sol.update!(assignee_ids: [ users(:one).id ], due_on: due)
    sol.use!
    card.update!(owner: users(:one), exec_area: @area, kpi:, goal: "2 ou menos", measure_start: Date.current + 6, measure_end: Date.current + 30)
    Current.reset
    card.reload
  end

  def queue_status = find("[role=dialog] [role=status]")

  test "fila percorre com Pular, j/k e setas, resolve uma pendência e termina" do
    ready = planned("Pedidos se perdem", "Canal único")
    incomplete = planned("Notas atrasam", "Lembrete automático", kpi: nil)
    @project.cards.create!(title: "Boletos vencem", area: @area)

    sign_in users(:one)
    find("button", text: /Resolver pendências\s*3/).click
    within("[role=dialog]") do
      assert_text "1 de 3 · Plano pronto pra executar"
      assert_no_button "Anterior"
      # Pular deixa a pendência como está.
      click_on "Pular"
      assert_text "2 de 3 · Plano incompleto"
      assert_selector "h2", text: "Notas atrasam"
      assert_button "Anterior"
    end
    keys = page.driver.browser.keyboard
    find("[role=dialog] h2").click
    keys.type("k")
    assert_text "1 de 3 · Plano pronto pra executar"
    keys.type("j")
    assert_text "2 de 3 · Plano incompleto"
    keys.type(:left)
    assert_text "1 de 3"
    keys.type(:right)
    assert_text "2 de 3 · Plano incompleto"
    assert ready.reload.planning?

    within("[role=dialog]") do
      fill_in "KPI", with: "Notas emitidas no prazo"
      find_field("KPI").send_keys(:tab)
      assert_text "Resolvida"
      click_on "Próxima"
      assert_text "3 de 3 · Sem ideia com nota"
      assert_selector "h2", text: "Boletos vencem"
      click_on "Concluir"
    end
    assert_text "Pendências revisadas"
    assert_no_selector "[role=dialog]"
    assert_equal "Notas emitidas no prazo", incomplete.reload.kpi
    assert_equal "queue", incomplete.activity_logs.order(:seq).last.via
  end

  test "subtarefa atrasada na fila: finaliza ali mesmo e a pendência fica resolvida" do
    card = planned("Pedidos se perdem", "Canal único")
    as(users(:one))
    card.move_to!(2)
    sub = card.children.sole
    sub.update!(due_date: Date.current - 2)
    Current.reset

    sign_in users(:one)
    find("button", text: /Resolver pendências/).click
    within("[role=dialog]") do
      click_on "Pular" until page.has_selector?("h2", text: "Canal único", wait: 1)
      assert_text "Subtarefa atrasada desde"
      assert_text "Dentro de Pedidos se perdem"
      assert_no_text "Nova ideia"
      click_on "Finalizar Canal único"
      assert_text "Resolvida"
    end
    assert sub.reload.finished?
    assert_equal "queue", sub.activity_logs.order(:seq).last.via
  end

  test "tecla o abre um card pelo título no modal rápido, sem sair da tela" do
    planned("Pedidos se perdem", "Canal único")
    sign_in users(:one)
    visit "/projects/#{@project.id}/medir"
    assert_text "Deu certo?"
    find("body").send_keys("o")
    within("[role=dialog]") do
      find("input[placeholder='Abrir card pelo título…']").set("pedidos")
      find("[role=option]", text: "Pedidos se perdem").click
    end
    within("[role=dialog]") { assert_selector "h2", text: "Pedidos se perdem" }
    assert_current_path "/projects/#{@project.id}/medir"
    assert_no_current_path(/card=/)

    # Ctrl/⌘ K continua com a busca completa: cards abrem no painel.
    find("body").send_keys(:escape)
    assert_no_selector "[role=dialog]"
    page.driver.browser.keyboard.type([ :control, "k" ])
    within("[role=dialog]") do
      find("input[placeholder='Buscar card, solução, comentário ou tela…']").set("pedidos")
      find("[role=option]", text: /\APedidos se perdem/).click
    end
    assert_current_path(/card=/)
  end

  test "Fazer abre em Hoje: atrasados primeiro, depois pela nota, e o cronômetro ligado" do
    strong = planned("Pedidos se perdem", "Canal único")
    weak = planned("Notas atrasam", "Lembrete automático", ice: [ 3, 3, 3 ])
    later = planned("Estoque some", "Inventário semanal", ice: [ 10, 10, 10 ], due: Date.current + 20)
    timed = planned("Boletos vencem", "Débito automático")
    as(users(:one))
    [ strong, weak, later ].each { it.move_to!(2) }
    weak.children.sole.update!(due_date: Date.current - 2)
    # Começa no futuro: não é de hoje.
    later.children.sole.update!(starts_on: Date.current + 3)
    TimeEntry.start!(user: users(:one), card: timed, via: "card")
    Current.reset

    sign_in users(:one)
    visit "/projects/#{@project.id}/fazer"
    assert_selector "[data-state=on]", text: "Hoje 3"
    rows = all("ul[aria-label='Hoje'] > li", count: 3)
    assert_match "Lembrete automático", rows[0].text
    assert_match(/atrasada desde/, rows[0].text)
    assert_match "Canal único", rows[1].text
    assert_match "Boletos vencem", rows[2].text
    within(rows[2]) { assert_button "Parar cronômetro de Boletos vencem" }
    assert_no_text "Inventário semanal"

    click_on "Prioridade"
    assert_text "Inventário semanal"
  end

  test "Fazer sem nada do dia abre na ordem de sempre" do
    later = planned("Estoque some", "Inventário semanal")
    as(users(:one))
    later.move_to!(2)
    later.children.sole.update!(starts_on: Date.current + 3)
    Current.reset

    sign_in users(:one)
    visit "/projects/#{@project.id}/fazer"
    assert_selector "[data-state=on]", text: "Prioridade"
    assert_text "Inventário semanal"
    assert_selector "button", text: "Hoje 0"
  end
end
