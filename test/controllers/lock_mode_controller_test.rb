require "test_helper"

# Pular etapa (modo aviso), criar em qualquer etapa, ICE por card e autonomia de quem participa.
class LockModeControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two), lock_mode: "warn")
    @card = @project.cards.create!(title: "Orçamentos demoram", area: @project.areas.first)
  end

  test "aviso sem justificativa devolve o que falta para o cliente pedir" do
    sign_in_as users(:one)
    post move_card_path(@card), params: { stage: 2 }, headers: { "X-Rumo-Via" => "board" }
    assert @card.reload.idea?
    refused = flash[:inertia]["refused"].stringify_keys
    assert_equal [ @card.id, 2, true ], refused.values_at("cardId", "to", "reason")
    assert_includes refused["missing"].map { it.stringify_keys["key"] }, "impact"
  end

  test "aviso com justificativa move e grava o pulo com a origem" do
    sign_in_as users(:one)
    post move_card_path(@card), params: { stage: 2, reason: "Cliente pediu" }, headers: { "X-Rumo-Via" => "card" }
    assert @card.reload.executing?
    log = @card.activity_logs.find_by!(what: "stage.skip")
    assert_equal [ "Cliente pediu", "card" ], [ log.to_value, log.via ]
  end

  test "cria card direto numa etapa, com ICE desligado" do
    sign_in_as users(:one)
    post project_cards_path(@project), params: { title: "Já rodando", stage: 2, ice_enabled: false }, headers: { "X-Rumo-Via" => "new_problem" }
    card = @project.cards.find_by!(title: "Já rodando")
    assert card.executing?
    assert_equal false, card.ice_enabled
  end

  test "no modo trava o card nasce em Ideia mesmo pedindo outra etapa" do
    @project.update!(lock_mode: "strict")
    sign_in_as users(:one)
    post project_cards_path(@project), params: { title: "Começo", stage: 3 }
    assert @project.cards.find_by!(title: "Começo").idea?
  end

  test "colaborador responsável muda a etapa do card, mas não cancela" do
    @card.update!(owner: users(:two), impact: "Responder em 1 dia")
    sign_in_as users(:two)
    post move_card_path(@card), params: { stage: 1, reason: "Já sabemos a solução" }
    assert @card.reload.planning?
    post cancel_card_path(@card), params: { reason: "Sem verba" }
    assert @card.reload.planning?
  end

  test "liga e desliga o ICE do card pela edição" do
    sign_in_as users(:one)
    patch card_path(@card), params: { ice_enabled: false }, headers: { "X-Rumo-Via" => "card" }
    assert_equal false, @card.reload.ice_enabled
    patch card_path(@card), params: { ice_enabled: "" }, headers: { "X-Rumo-Via" => "card" }
    assert_nil @card.reload.ice_enabled
  end

  test "admin muda o modo de trava; colaborador não" do
    sign_in_as users(:two)
    patch "/projects/#{@project.id}", params: { lock_mode: "free" }
    assert @project.reload.lock_warn?
    sign_in_as users(:one)
    patch "/projects/#{@project.id}", params: { lock_mode: "free" }
    assert @project.reload.lock_free?
  end

  test "gestor cria área pelo Novo problema" do
    gestor = User.create!(name: "Gil Gestor", email_address: "gil@example.com", password: "password123")
    @project.memberships.create!(user: gestor, role: "gestor", accepted_at: Time.current)
    sign_in_as gestor
    assert_difference -> { @project.areas.count } => 1 do
      post project_areas_path(@project), params: { name: "Jurídico" }
    end
    sign_in_as users(:two)
    assert_no_difference -> { @project.areas.count } do
      post project_areas_path(@project), params: { name: "Outra" }
    end
  end

  test "o card leva canMove e ICE próprios" do
    @card.update!(owner: users(:two), ice_enabled: false)
    sign_in_as users(:two)
    get project_path(@project)
    card = inertia_props["project"]["cards"].find { it["id"] == @card.id }
    assert_equal [ true, false, false ], card.values_at("canMove", "scored", "iceEnabled")
    assert_equal "warn", inertia_props["project"]["lockMode"]
  end
end
