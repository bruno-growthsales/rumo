require "application_system_test_case"

# Lista única de subtarefas no painel do card: criar em qualquer nível (a sub da sub),
# marcar, recolher, reordenar e o caminho de volta para o card de cima. Ideias nos problemas.
class CardTreeTest < ApplicationSystemTestCase
  # Fotos para conferir o visual (RUMO_SHOTS=pasta); espera a animação do painel.
  SHOTS = ENV["RUMO_SHOTS"]

  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @project.update!(flow: "tasks")
    @card = @project.cards.create!(title: "Lançar o app na loja", area: @project.areas.first, owner: users(:one), due_date: Date.current + 10)
  end

  def shot(name) = SHOTS && sleep(0.6) && page.save_screenshot(File.join(SHOTS, "#{name}.png"))

  def item(title) = find("[data-testid=subtask][data-title='#{title}']", match: :first)
  # Filhos de um item, procurados de novo a cada tentativa (o item pode ser redesenhado na CI).
  def inside(title) = "[data-testid=subtask][data-title='#{title}'] [data-testid=subtask]"

  # Menu do item (fora do painel, no portal) → "Nova subtarefa dentro".
  def add_inside(title)
    within("[role=dialog]") do
      item(title).find(:xpath, "./div").hover
      click_on "Ações de #{title}"
    end
    find("[role=menuitem]", text: "Nova subtarefa dentro").click
  end

  test "cria a sub da sub pela tela, marca, recolhe e volta ao card de cima" do
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    within("[role=dialog]") do
      within("section[aria-label='Subtarefas']") { click_on "Subtarefa" }
      find("input[aria-label='Nova subtarefa']").fill_in(with: "Publicar na loja\n")
      assert_field "Nova subtarefa", with: ""
      find("input[aria-label='Nova subtarefa']").fill_in(with: "Tela de login\n")
      assert_selector "[data-testid=subtask]", count: 2
    end

    # Segundo nível pelo menu do item; Enter cria e mantém o campo.
    add_inside("Publicar na loja")
    within("[role=dialog]") do
      find("input[aria-label='Nova subtarefa dentro']").fill_in(with: "Escrever descrição\n")
      assert_selector inside("Publicar na loja"), text: "Escrever descrição"
      find("input[aria-label='Nova subtarefa dentro']").fill_in(with: "Gravar vídeo\n")
      assert_selector inside("Publicar na loja"), count: 2
    end

    # Terceiro nível: a sub da sub.
    add_inside("Gravar vídeo")
    within("[role=dialog]") do
      find("input[aria-label='Nova subtarefa dentro']").fill_in(with: "Roteiro de 30s\n")
      assert_selector inside("Gravar vídeo"), text: "Roteiro de 30s"
      find("input[aria-label='Nova subtarefa dentro']").send_keys(:escape)
      assert_no_selector "input[aria-label='Nova subtarefa dentro']"
    end
    pub = @card.children.find_by!(title: "Publicar na loja")
    video = pub.children.find_by!(title: "Gravar vídeo")
    assert_equal [ "Roteiro de 30s" ], video.children.map(&:title)

    # Marcar a caixinha finaliza; o contador do item de cima acompanha.
    within("[role=dialog]") do
      find("button[role=checkbox][aria-label='Finalizar Escrever descrição']").click
      assert_selector "button[role=checkbox][aria-label='Reabrir Escrever descrição'][aria-checked=true]"
      assert_selector "[data-testid=subtask][data-title='Publicar na loja'] > div", text: "1/2"
    end
    assert pub.children.find_by!(title: "Escrever descrição").finished?
    shot "subtarefas-arvore"

    # Recolher esconde os níveis de baixo; expandir traz de volta.
    within("[role=dialog]") do
      click_on "Recolher Publicar na loja"
      assert_no_text "Roteiro de 30s"
      click_on "Expandir Publicar na loja"
      assert_text "Gravar vídeo"
      # Subir a subtarefa entre as irmãs.
      item("Tela de login").find(:xpath, "./div").hover
      click_on "Ações de Tela de login"
    end
    find("[role=menuitem]", text: "Subir").click
    assert_selector "[role=dialog] [data-testid=subtask]", text: "Tela de login"
    assert_selector "[role=dialog] [role=tree] > li:first-child", text: "Tela de login"
    assert_equal [ "Tela de login", "Publicar na loja" ], @card.reload.children.map(&:title)

    # Entrar na subtarefa e voltar pelo caminho.
    within("[role=dialog]") { click_on "Abrir Gravar vídeo" }
    within("[role=dialog]") do
      assert_selector "h2", text: "Gravar vídeo"
      within("nav[aria-label='Dentro de']") { assert_text "Publicar na loja" }
      click_on "Voltar para Publicar na loja"
      assert_selector "h2", text: "Publicar na loja"
    end
    assert @project.activity_intact?
  end

  test "Tab entra no item de cima ao criar" do
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    within("[role=dialog]") do
      find("input[aria-label='Nova subtarefa']").fill_in(with: "Site\n")
      assert_selector "[data-testid=subtask]", text: "Site"
      find("input[aria-label='Nova subtarefa']").fill_in(with: "Textos")
      find("input[aria-label='Nova subtarefa']").send_keys(:tab)
      find("input[aria-label='Nova subtarefa dentro']", wait: 3).send_keys(:enter)
      assert_selector inside("Site"), text: "Textos"
    end
    assert_equal [ "Textos" ], @card.children.sole.children.map(&:title)
  end

  test "nos problemas, ideias com nota e Usar vira subtarefa" do
    @project.update!(flow: "problems")
    @card.update!(impact: "Mais downloads")
    @card.add_solution!(title: "Landing com depoimentos", impact: 8, confidence: 7, ease: 6)
    @card.add_solution!(title: "Vídeo curto na loja", impact: 6, confidence: 5, ease: 9)
    @card.comments.create!(user: users(:one), body: "Começando hoje")
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    within("[role=dialog]") do
      within("section[aria-label='Ideias']") do
        assert_text "Landing com depoimentos"
        assert_text "Vídeo curto na loja"
      end
      assert_selector "section[aria-label='Subtarefas']"
    end
    shot "ideias-problemas"
    within("[role=dialog]") { click_on "Usar Landing com depoimentos" }
    within("[role=dialog]") do
      within("section[aria-label='Subtarefas']") { assert_text "Landing com depoimentos" }
      within("section[aria-label='Ideias']") { assert_no_text "Landing com depoimentos" }
    end
    sub = @card.children.sole
    assert_equal @card.solutions.find_by!(title: "Landing com depoimentos").id, sub.solution_id
  end
end
