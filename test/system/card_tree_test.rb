require "application_system_test_case"

# Tarefa › Subtarefas › Passos no painel do card: criar, marcar, renomear,
# passo que vira subtarefa e o caminho de volta para a tarefa de cima.
class CardTreeTest < ApplicationSystemTestCase
  SHOTS = ENV["RUMO_SHOTS"]

  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @project.update!(flow: "tasks")
    @card = @project.cards.create!(title: "Lançar o app na loja", area: @project.areas.first, owner: users(:one), due_date: Date.current + 10)
  end

  # Fotos do painel para conferir o visual (RUMO_SHOTS=pasta); espera a animação do painel.
  def shot(name) = SHOTS && sleep(0.6) && page.save_screenshot(File.join(SHOTS, "#{name}.png"))

  test "cria subtarefa e passos, transforma passo em subtarefa e navega entre pai e filho" do
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    within("[role=dialog]") do
      # Os dois "+" ficam à vista logo abaixo do título.
      within("section[aria-label='Subtarefas']") { click_on "Subtarefa" }
      find("input[aria-label='Nova subtarefa']").fill_in(with: "Tela de login\n")
      within("section[aria-label='Subtarefas']") { assert_text "Tela de login" }
      assert_field "Nova subtarefa", with: ""

      within("section[aria-label='Passos']") { click_on "Passo" }
      find("input[aria-label='Novo passo']").fill_in(with: "Escrever descrição da loja\n")
      assert_selector "[data-testid=step-row]", text: "Escrever descrição da loja"
      find("input[aria-label='Novo passo']").fill_in(with: "Gravar vídeo\n")
      assert_selector "[data-testid=step-row]", count: 2
      find("button[role=checkbox][aria-label='Concluir Escrever descrição da loja']").click
      assert_selector "button[role=checkbox][aria-checked=true]"

      # Renomear: clique no texto, Enter salva.
      click_on "Renomear Gravar vídeo"
      find("input[aria-label='Renomear Gravar vídeo']").fill_in(with: "Gravar vídeo de 30s\n")
      assert_selector "[data-testid=step-row]", text: "Gravar vídeo de 30s"
    end
    assert_equal [ [ "Escrever descrição da loja", true ], [ "Gravar vídeo de 30s", false ] ], @card.reload.steps.map { [ it.title, it.done ] }
    shot "painel-tarefa"

    # Aprofundar: o passo vira subtarefa.
    within("[role=dialog]") do
      find("[data-testid=step-row]", text: "Gravar vídeo de 30s").hover
      click_on "Ações de Gravar vídeo de 30s"
    end
    find("[role=menuitem]", text: "Transformar em subtarefa").click
    within("[role=dialog] section[aria-label='Subtarefas']") { assert_text "Gravar vídeo de 30s" }
    assert_no_selector "[data-testid=step-row]", text: "Gravar vídeo de 30s"
    assert_equal [ "Tela de login", "Gravar vídeo de 30s" ], @card.reload.children.map(&:title)
    assert_includes @card.activity_logs.pluck(:what), "step.to_subtask"

    # Entrar na subtarefa: caminho "Tarefa › Subtarefa" e volta ao pai.
    click_on "Abrir Tela de login"
    within("[role=dialog]") do
      assert_selector "h2", text: "Tela de login"
      within("nav[aria-label='Dentro de']") { assert_text "Lançar o app na loja" }
      find("input[aria-label='Novo passo']").fill_in(with: "Validar senha\n")
      assert_selector "[data-testid=step-row]", text: "Validar senha"
    end
    shot "painel-subtarefa"
    within("[role=dialog]") { click_on "Voltar para Lançar o app na loja" }
    assert_selector "[role=dialog] h2", text: "Lançar o app na loja"
    within("[role=dialog] section[aria-label='Subtarefas']") { assert_text "0 de 1 concluídos" }
    assert @project.activity_intact?
  end

  test "nos problemas, soluções seguem no painel e as seções secundárias abrem e fecham" do
    @project.update!(flow: "problems")
    sol = @card.solutions.create!(title: "Landing com depoimentos", impact: 8, confidence: 7, ease: 6, in_use: true)
    sol.steps.create!(title: "Coletar depoimentos")
    @card.add_step!(title: "Revisar textos")
    @card.comments.create!(user: users(:one), body: "Começando hoje")
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    within("[role=dialog]") do
      assert_selector "section[aria-label='Subtarefas']"
      assert_selector "section[aria-label='Passos']", text: "Revisar textos"
      assert_text "Landing com depoimentos"
      assert_text "Começando hoje"
      assert_no_text "Nenhuma ligação"
    end
    shot "painel-problema"
    within("[role=dialog]") { click_on "Dependências e ligações: Dependências" }
    within("[data-slot=popover-content]") { assert_text "Nada ligado" }
  end
end
