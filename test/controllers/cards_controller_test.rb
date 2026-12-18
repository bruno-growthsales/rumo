require "test_helper"

class CardsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    Current.reset
  end

  test "cria problema com a primeira ideia" do
    sign_in_as users(:one)
    assert_difference -> { @project.cards.count } => 1, -> { Solution.count } => 1 do
      post project_cards_path(@project), params: { title: "Boletos vencem", impact: "Em dia", area_id: @project.areas.first.id, idea: { title: "Avisar", impact: 8, confidence: 8, ease: 8 } }
    end
    assert_redirected_to project_path(@project, card: Card.last.id)
  end

  test "cria no projeto escolhido, entre os do usuário" do
    other = build_project(admin: users(:two), gestor: users(:one))
    sign_in_as users(:one)
    assert_difference -> { other.cards.count } => 1 do
      post project_cards_path(other), params: { title: "Notas atrasam", area_id: other.areas.first.id }, headers: { "X-Rumo-Via" => "new_problem" }
    end
    assert_redirected_to project_path(other, card: other.cards.last.id)
  end

  test "não cria em projeto onde é leitor nem em projeto alheio" do
    reader = build_project(admin: users(:two), leitor: users(:one))
    sign_in_as users(:one)
    assert_no_difference -> { reader.cards.count } do
      post project_cards_path(reader), params: { title: "Lido" }
    end
    assert_redirected_to root_path

    outsider = User.create!(name: "Fora", email_address: "fora@example.com", password: "password123")
    sign_in_as outsider
    post project_cards_path(@project), params: { title: "Invadido" }
    assert_response :not_found
  end

  test "lista só os projetos onde pode criar, com as áreas" do
    build_project(admin: users(:two), leitor: users(:one))
    sign_in_as users(:one)
    get project_path(@project)
    create_in = inertia_props["createIn"]
    assert_equal [ @project.id ], create_in.map { |p| p["id"] }
    assert_equal @project.areas.map(&:name), create_in.first["areas"].map { |a| a["name"] }
  end

  test "salvar e criar ideias volta ao quadro e pede o modal rápido do card" do
    sign_in_as users(:one)
    post project_cards_path(@project), params: { title: "Boletos vencem", then: "quick" }, headers: { "X-Rumo-Via" => "new_problem" }
    card = @project.cards.find_by!(title: "Boletos vencem")
    assert_redirected_to project_path(@project)
    assert_equal card.id, flash[:inertia]["quick"]
  end

  test "mudança de etapa recusada por requisito avisa o card, sem erro" do
    idea = @project.cards.create!(title: "Sem impacto", area: @project.areas.first)
    sign_in_as users(:one)
    post move_card_path(idea), params: { stage: 2 }, headers: { "X-Rumo-Via" => "board" }
    assert idea.reload.idea?
    assert_equal({ "cardId" => idea.id, "to" => 2 }, flash[:inertia]["refused"].stringify_keys)
    assert_nil flash[:alert]
  end

  test "move registra a etapa e o lugar da mudança" do
    sign_in_as users(:one)
    post move_card_path(@card), params: { stage: 2 }, headers: { "X-Rumo-Via" => "board" }
    assert @card.reload.executing?
    log = @card.activity_logs.order(:seq).last
    assert_equal [ "stage", "1", "2", "board" ], [ log.what, log.from_value, log.to_value, log.via ]
  end

  test "cancelar manda o aviso com desfazer, e desfazer volta para a etapa de antes" do
    sign_in_as users(:one)
    post cancel_card_path(@card), params: { reason: "Sem verba" }, headers: { "X-Rumo-Via" => "card" }
    assert @card.reload.canceled?
    assert_equal({ "cardId" => @card.id, "message" => "Card cancelado" }, flash.inertia[:canceled].stringify_keys)

    post reopen_card_path(@card), params: { undo: true }, headers: { "X-Rumo-Via" => "card" }
    assert @card.reload.planning?
    assert_equal "Card de volta em Planejamento", flash[:notice]
    log = @card.activity_logs.order(:seq).last
    assert_equal [ "stage", "5", "1", "card" ], [ log.what, log.from_value, log.to_value, log.via ]
  end

  test "reabrir sem desfazer volta para Ideia" do
    sign_in_as users(:one)
    @card.cancel!("Sem verba")
    post reopen_card_path(@card)
    assert @card.reload.idea?
  end

  test "colaborador não cancela nem desfaz" do
    sign_in_as users(:two)
    post cancel_card_path(@card), params: { reason: "Sem verba" }
    assert @card.reload.planning?
  end

  test "colaborador não muda de etapa" do
    sign_in_as users(:two)
    post move_card_path(@card), params: { stage: 2 }
    assert @card.reload.planning?
  end

  test "não acessa card de projeto alheio" do
    outsider = User.create!(name: "Fora", email_address: "fora@example.com", password: "password123")
    sign_in_as outsider
    patch card_path(@card), params: { title: "Invadido" }
    assert_response :not_found
    assert_equal "Pedidos se perdem", @card.reload.title
  end

  test "caixinha da subtarefa finaliza e desmarcar volta para a etapa de antes" do
    sign_in_as users(:one)
    sub = @card.add_subtask!({ title: "Configurar" }, creator: users(:one))
    post check_card_path(sub), params: { done: true }, headers: { "X-Rumo-Via" => "card" }
    assert sub.reload.finished?
    post check_card_path(sub), params: { done: false }, headers: { "X-Rumo-Via" => "card" }
    assert sub.reload.idea?
    assert_equal [ [ "0", "4" ], [ "4", "0" ] ], sub.activity_logs.where(what: "stage").order(:seq).map { [ it.from_value, it.to_value ] }
    assert_equal %w[card], sub.activity_logs.where(what: "stage").pluck(:via).uniq
  end

  test "reordena as subtarefas irmãs" do
    sign_in_as users(:one)
    a, b, c = %w[A B C].map { @card.add_subtask!({ title: it }, creator: users(:one)) }
    post reorder_children_card_path(@card), params: { ids: [ c.id, a.id, b.id ] }
    assert_equal %w[C A B], @card.reload.children.map(&:title) - [ "Canal único" ]
  end

  test "página do projeto renderiza com Inertia" do
    sign_in_as users(:one)
    get project_path(@project)
    assert_response :success
    assert_includes response.body, "projects/show"
  end

  test "gestor reordena cards da coluna" do
    sign_in_as users(:one)
    other = @project.cards.create!(title: "Outro", area: @project.areas.first, stage: :planning)
    post reorder_project_cards_path(@project), params: { ids: [ other.id, @card.id ] }
    assert_equal [ 0, 1 ], [ other.reload.position, @card.reload.position ]
  end

  test "colaborador não reordena" do
    sign_in_as users(:two)
    post reorder_project_cards_path(@project), params: { ids: [ @card.id ] }
    assert_redirected_to root_path
  end
end
