require "test_helper"

class StatusUpdatesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    @card.move_to!(2)
    Current.reset
  end

  test "quem edita o card posta status, com a origem no histórico" do
    sign_in_as users(:one)
    assert_difference -> { StatusUpdate.count } => 1 do
      post card_status_updates_path(@card), params: { health: "at_risk", note: "Esperando o fornecedor" }, headers: { "X-Rumo-Via" => "card" }
    end
    assert_redirected_to project_path(@project, card: @card.id)
    log = @project.activity_logs.reorder(:seq).last
    assert_equal [ "status.at_risk", "card", "Ana Souza" ], [ log.what, log.via, log.actor_name ]
  end

  test "quem não pode editar o card não posta" do
    other = @project.cards.create!(title: "Do Ana", area: @project.areas.first)
    other.update_columns(stage: Card.stages[:executing])
    sign_in_as users(:two)
    assert_no_difference(-> { StatusUpdate.count }) { post card_status_updates_path(other), params: { health: "on_track" } }
    reader = build_project(admin: users(:two), leitor: users(:one))
    card = reader.cards.create!(title: "Alheio", area: reader.areas.first)
    sign_in_as users(:one)
    assert_no_difference(-> { StatusUpdate.count }) { post card_status_updates_path(card), params: { health: "on_track" } }
    alien = build_project(admin: users(:two)).cards.create!(title: "Segredo", area: Area.last)
    post card_status_updates_path(alien), params: { health: "on_track" }
    assert_response :not_found
  end

  test "saúde inválida volta com erro" do
    sign_in_as users(:one)
    post card_status_updates_path(@card), params: { health: "verde" }, headers: { "HTTP_REFERER" => project_path(@project) }
    assert_equal 0, StatusUpdate.count
    assert_redirected_to project_path(@project)
  end

  test "aba Equipe e o último status no card e no histórico do card" do
    Current.session = users(:one).sessions.create!
    StatusUpdate.post!(card: @card, user: users(:one), health: "on_track", note: "Tudo certo")
    Current.reset
    sign_in_as users(:one)
    get project_path(@project, view: "equipe", card: @card.id)
    assert_response :success
    props = inertia_props
    assert_equal "equipe", props["view"]
    card = props["project"]["cards"].find { it["id"] == @card.id }
    assert_equal [ "on_track", "Tudo certo" ], card["status"].values_at("health", "note")
    assert card["lastActivityAt"]
    assert_equal 3, props["project"]["staleDays"]
    assert_equal [ "Tudo certo" ], props["history"]["statuses"].map { it["note"] }
    get all_projects_path("equipe")
    assert_response :success
  end

  test "admin muda os dias até pedir status" do
    sign_in_as users(:one)
    patch "/projects/#{@project.id}", params: { status_stale_days: 5 }
    assert_equal 5, @project.reload.status_stale_days
    patch "/projects/#{@project.id}", params: { status_stale_days: 0 }
    assert_equal 5, @project.reload.status_stale_days
  end
end
