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
