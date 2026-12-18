require "application_system_test_case"

# Fila de pendências e BI com filtros (telas que vieram do design).
class ScreensTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    Current.reset
  end

  test "resolver pendências passa card a card e termina" do
    sign_in users(:one)
    assert_text "Qual problema estamos resolvendo?"
    find("body").send_keys("p")
    assert_text "1 de 1 · Plano pronto pra executar"
    click_on "Concluir"
    assert_text "Pendências revisadas"
  end

  test "fila usa o modal rápido: preenche o plano e passa para a próxima" do
    loose = @project.cards.create!(title: "Notas atrasam", impact: "Em dia", area: @project.areas.first)
    loose.update_columns(stage: Card.stages[:planning])
    sign_in users(:one)
    find("body").send_keys("p")
    within("[role=dialog]") do
      assert_text "1 de 2 · Plano pronto pra executar"
      assert_selector "h2", text: "Pedidos se perdem"
      click_on "Próxima"
      assert_text "2 de 2 · Plano incompleto"
      assert_selector "h2", text: "Notas atrasam"
      fill_in "KPI", with: "Notas emitidas no prazo"
      find_field("KPI").send_keys(:tab)
      assert_no_text "falta: escolher a solução que vai usar, responsável e prazo em cada solução em uso, responsável pelo card, área que executa, KPI,"
      click_on "Concluir"
    end
    assert_text "Pendências revisadas"
    assert_equal "Notas emitidas no prazo", loose.reload.kpi
    assert_equal "queue", loose.activity_logs.order(:seq).last.via
  end

  test "modal rápido da medição registra o resultado e finaliza" do
    @card.update_columns(stage: Card.stages[:measuring], measure_start: Date.current - 30, measure_end: Date.current - 1)
    sign_in users(:one)
    find("body").send_keys("p")
    within("[role=dialog]") do
      assert_text "1 de 1 · Medição encerrada, falta o resultado"
      fill_in "Resultado real", with: "1 pedido perdido"
      find_field("Resultado real").send_keys(:tab)
      find("[role=radio]", text: "Atingiu").click
      click_on "Ir pra Finalizado"
    end
    assert_text "Pendências revisadas"
    @card.reload
    assert @card.finished?
    assert_equal [ "1 pedido perdido", "hit" ], [ @card.result_real, @card.hit ]
  end

  test "BI mostra os indicadores e leva para a tela filtrada" do
    sign_in users(:one)
    visit "/projects/#{@project.id}/bi"
    assert_text "Sem responsável ou prazo"
    assert_text "Meta e resultado"

    # Etapas: clicar em Planejamento abre o Quadro só com essa etapa.
    within(:xpath, "//section[.//h2[text()='Etapas']]") { click_on "Planejamento" }
    assert_text "Qual problema estamos resolvendo?"
    assert_text "Pedidos se perdem"
    assert_selector "[role=search]", text: "Planejamento"
  end

  test "modal rápido cria ideia com os três sliders" do
    idea = @project.cards.create!(title: "Orçamentos demoram", area: @project.areas.first)
    sign_in users(:one)
    find("button[aria-label^='Nova ideia em Orçamentos']").click
    fill_in "Nova ideia", with: "Modelo pronto de orçamento"
    all("[role=dialog] [role=slider]").each { |s| 8.times { s.send_keys(:right) } }
    click_on "Salvar ideia"
    assert_selector "[role=dialog]", text: "Modelo pronto de orçamento"
    sol = idea.solutions.reload.first
    assert_equal [ 8, 8, 8 ], [ sol.impact, sol.confidence, sol.ease ]
  end

  test "fazer mostra a subtarefa atrasada" do
    Current.session = users(:one).sessions.create!
    @card.move_to!(2)
    late = Date.current - 2
    @card.children.sole.update!(due_date: late)
    Current.reset

    sign_in users(:one)
    visit "/projects/#{@project.id}/fazer"
    assert_selector ".text-danger-2", text: /\Aatrasada desde #{late.day} \S+\z/
  end

  test "lista edita as datas da ideia na própria linha" do
    Current.session = users(:one).sessions.create!
    idea = @card.add_solution!(title: "Planilha compartilhada", impact: 5, confidence: 5, ease: 5, due_on: Date.current + 3)
    Current.reset
    sign_in users(:one)
    click_on "Lista"
    click_on "1 não escolhida"
    find("button[aria-label^='Datas de #{idea.title}']").click
    within("[data-slot=popover-content]") do
      day = (Date.current + 1).day.to_s
      first("button", text: /\A#{day}\z/).click
      first("button", text: /\A#{day}\z/).click
    end
    assert_equal Date.current + 1, idea.reload.due_on
  end
end
