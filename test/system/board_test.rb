require "application_system_test_case"

class BoardTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    Current.reset
  end

  test "entra, vê o quadro e abre a gaveta do card" do
    sign_in users(:one)
    assert_text "Qual problema estamos resolvendo?"
    within("section[aria-label='Planejamento']") { click_on "Pedidos se perdem" }
    assert_text "Pronto para Executando."
    click_on "Ir pra Executando"
    assert_text "Movido pra Executando"
    assert @card.reload.executing?
  end

  test "move o card de etapa pelo teclado, sem arrastar" do
    sign_in users(:one)
    button = find_button("Mover Pedidos se perdem", visible: :all)
    button.send_keys(:enter)
    find("[role=menuitem]", text: "Mover para Executando").send_keys(:enter)
    assert_selector "[role=status]", text: "Pedidos se perdem está em Executando", visible: :all
    assert @card.reload.executing?
    assert_equal "Mover Pedidos se perdem", page.evaluate_script("document.activeElement.getAttribute('aria-label')")
  end

  test "reordena a coluna pelo teclado na ordem manual" do
    other = @project.cards.create!(title: "Notas atrasam", area: @project.areas.first)
    other.update_columns(stage: Card.stages[:planning], position: 0)
    @card.update_column(:position, 1)
    sign_in users(:one)
    find("[role=radio]", text: "Manual").click
    find_button("Mover Notas atrasam", visible: :all).send_keys(:enter)
    find("[role=menuitem]", text: "Descer na coluna").send_keys(:enter)
    assert_selector "[role=status]", text: "Notas atrasam está em Planejamento", visible: :all
    assert_operator other.reload.position, :>, @card.reload.position
  end

  test "cria um problema com a primeira ideia" do
    sign_in users(:one)
    click_on "Novo problema"
    fill_in "Qual é o problema?", with: "Boletos vencem sem aviso"
    fill_in "Primeira ideia (opcional)", with: "Avisar por mensagem"
    click_on "Criar problema"
    assert_text "Problema criado"
    assert_equal 1, @project.cards.find_by(title: "Boletos vencem sem aviso").solutions.count
  end

  test "cria o problema em outro projeto e já abre o modal rápido pra anotar ideias" do
    other = build_project(admin: users(:two), gestor: users(:one))
    other.update!(name: "Financeiro")
    sign_in users(:one)
    click_on "Novo problema"
    within("[role=dialog]") do
      fill_in "Qual é o problema?", with: "Notas fiscais atrasam"
      find("[aria-label='Projeto']").click
    end
    find("[role=option]", text: "Financeiro").click
    within("[role=dialog]") { find("[aria-label='Área']").click }
    find("[role=option]", text: other.areas.first.name).click
    click_on "Salvar e criar ideias"
    assert_selector "[role=dialog] h2", text: "Notas fiscais atrasam"
    card = other.cards.find_by!(title: "Notas fiscais atrasam")
    assert_equal other.areas.first, card.area
    assert_equal "/projects/#{other.id}", page.current_path

    # O modal rápido já está pronto pra primeira ideia.
    fill_in "Nova ideia", with: "Emitir na hora da venda"
    all("[role=dialog] [role=slider]").each { |s| 7.times { s.send_keys(:right) } }
    click_on "Salvar ideia"
    assert_selector "[role=dialog]", text: "Emitir na hora da venda"
    assert_equal [ "Emitir na hora da venda" ], card.solutions.reload.map(&:title)
  end

  test "mudança de etapa recusada abre o modal rápido com o que falta" do
    idea = @project.cards.create!(title: "Orçamentos demoram", area: @project.areas.first)
    sign_in users(:one)
    find_button("Mover Orçamentos demoram", visible: :all).send_keys(:enter)
    find("[role=menuitem]", text: "Mover para Planejamento").send_keys(:enter)
    within("[role=dialog]") do
      assert_selector "h2", text: "Orçamentos demoram"
      assert_text "Para ir para Planejamento, falta: impacto desejado, uma ideia com nota ICE."
      fill_in "Impacto desejado", with: "Resposta no mesmo dia"
      find_field("Impacto desejado").send_keys(:tab)
      assert_text "Para ir para Planejamento, falta: uma ideia com nota ICE."
    end
    assert_no_text "Falta: impacto"
    assert idea.reload.idea?
    assert_equal "Resposta no mesmo dia", idea.impact
    assert_equal "quick", idea.activity_logs.order(:seq).last.via
  end

  test "modal rápido de um card em execução pede a entrega" do
    @card.move_to!(2)
    sign_in users(:one)
    find("button[aria-label='Nova solução em Pedidos se perdem']").click
    within("[role=dialog]") do
      assert_field "Nova solução"
      fill_in "Entrega realizada", with: "Canal único no ar"
      click_on "Descartar"
      assert_no_field "Nova solução"
    end
    assert_equal "Canal único no ar", @card.reload.delivery
  end

  test "edita a nota ICE de uma ideia" do
    idea = @project.cards.create!(title: "Orçamentos demoram", area: @project.areas.first)
    idea.solutions.create!(title: "Modelo pronto", impact: 5, confidence: 5, ease: 5)
    sign_in users(:one)
    click_on "Modelo pronto"
    # Slider de Impacto pelo teclado: de 5 para 9.
    slider = all("[role=slider]").first
    4.times { slider.send_keys(:right) }
    click_on "Salvar"
    assert_no_selector "[role=dialog]"
    assert_equal 9, idea.solutions.first.reload.impact
  end

  test "filtra por texto" do
    @project.cards.create!(title: "Outro assunto", area: @project.areas.first)
    sign_in users(:one)
    fill_in "Filtrar", with: "pedidos"
    assert_text "Pedidos se perdem"
    assert_no_text "Outro assunto"
  end

  test "comenta e menciona alguém" do
    sign_in users(:one)
    click_on "Pedidos se perdem"
    fill_in "Comentários", with: "@Caio Lima pode revisar?"
    click_on "Comentar"
    assert_selector "span", text: "@Caio Lima"
    assert_equal [ users(:two).id ], @card.comments.last.mentioned_user_ids
  end

  test "interface em inglês" do
    users(:one).update!(locale: "en")
    sign_in users(:one)
    assert_text "What problem are we solving?"
    click_on "Settings"
    assert_text "Interface language"
  end

  test "link direto abre o card" do
    sign_in users(:one)
    visit "/projects/#{@project.id}?card=#{@card.id}"
    assert_selector "[role=dialog]", text: "Pedidos se perdem"
  end
end
