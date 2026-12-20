require "test_helper"

# Subtarefas em níveis e datas pela interface e pelo MCP.
class SubtasksControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @parent = @project.cards.create!(title: "Lançar app", area: @project.areas.first)
  end

  test "cria subtarefa e volta com o pai aberto" do
    sign_in_as users(:one)
    assert_difference -> { @parent.children.count } => 1 do
      post project_cards_path(@project), params: { title: "Tela de login", parent_id: @parent.id }, headers: { "X-Rumo-Via" => "card" }
    end
    assert_redirected_to project_path(@project, card: @parent.id)
    child = @parent.children.last
    assert_equal "card", child.activity_logs.first.via
  end

  test "não pendura subtarefa em card de outro projeto" do
    alien = build_project(admin: users(:two)).cards.create!(title: "Segredo")
    sign_in_as users(:one)
    assert_no_difference -> { Card.count } do
      post project_cards_path(@project), params: { title: "Intrusa", parent_id: alien.id }
    end
  end

  test "salva início e prazo e recusa prazo antes do início" do
    sign_in_as users(:one)
    patch card_path(@parent), params: { starts_on: "2027-01-10", due_date: "2027-01-20" }, headers: { "X-Rumo-Via" => "card" }
    assert_equal [ Date.new(2027, 1, 10), Date.new(2027, 1, 20) ], [ @parent.reload.starts_on, @parent.due_date ]
    patch card_path(@parent), params: { due_date: "2027-01-01" }
    assert_equal Date.new(2027, 1, 20), @parent.reload.due_date
  end

  test "cancelar com children cancela os filhos abertos" do
    child = @project.cards.create!(title: "Filho", parent: @parent)
    sign_in_as users(:one)
    post cancel_card_path(@parent), params: { reason: "Mudou", children: "1" }, headers: { "X-Rumo-Via" => "card" }
    assert child.reload.canceled?
  end

  test "o quadro recebe pai, datas e progresso dos filhos" do
    child = @project.cards.create!(title: "Filho", parent: @parent, starts_on: Date.new(2027, 1, 1))
    sign_in_as users(:one)
    get project_path(@project)
    cards = inertia_props["project"]["cards"].index_by { it["id"] }
    assert_equal [ @parent.id, "2027-01-01" ], cards[child.id].values_at("parentId", "startsOn")
    assert_equal [ 0, 1 ], cards[@parent.id].values_at("childrenDone", "childrenTotal")
  end

  test "colaborador não pendura card em pai que não pode editar, nem em pai alheio" do
    @parent.update_columns(stage: 1)
    own = @project.cards.create!(title: "Meu card", creator: users(:two))
    alien = build_project(admin: users(:one)).cards.create!(title: "Outro projeto")
    sign_in_as users(:two)
    assert_no_difference -> { Card.count } do
      post project_cards_path(@project), params: { title: "Filho", parent_id: @parent.id }
    end
    patch card_path(own), params: { parent_id: @parent.id }
    assert_nil own.reload.parent_id
    patch card_path(own), params: { parent_id: alien.id }
    assert_nil own.reload.parent_id
  end

  test "mover para dentro de outro card: fim da lista, histórico com a origem, sem ciclo" do
    other = @project.cards.create!(title: "Divulgar app", area: @project.areas.first)
    @project.cards.create!(title: "Post", parent: other)
    child = @project.cards.create!(title: "Tela de login", parent: @parent)
    grandchild = @project.cards.create!(title: "Botão", parent: child)
    sign_in_as users(:one)

    patch card_path(child), params: { parent_id: other.id }, headers: { "X-Rumo-Via" => "card" }
    assert_equal other.id, child.reload.parent_id
    assert_equal [ "Post", "Tela de login" ], other.children.map(&:title)
    log = child.activity_logs.find_by!(what: "field.parent_id")
    assert_equal [ "Lançar app", "Divulgar app", "card" ], [ log.from_value, log.to_value, log.via ]

    patch card_path(other), params: { parent_id: grandchild.id }
    assert_nil other.reload.parent_id, "não entra num card que está dentro dele"

    patch card_path(child), params: { parent_id: "" }
    assert_nil child.reload.parent_id
    assert @project.activity_intact?
  end
end
