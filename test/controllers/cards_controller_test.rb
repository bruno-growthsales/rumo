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

  test "concluir todos os passos conclui a solução" do
    sign_in_as users(:one)
    sol = @card.solutions.first
    step = sol.steps.create!(title: "Único passo")
    post toggle_step_solution_path(sol), params: { step_id: step.id }
    assert sol.reload.done
    assert_equal "solution.done.on", @card.activity_logs.order(:seq).last.what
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
