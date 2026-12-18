require "test_helper"

# Ligações pela interface: permissão nos dois cards, histórico com origem e erros de validação.
class CardLinksControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), leitor: users(:two))
    @area = @project.areas.first
    @a = @project.cards.create!(title: "Contratar fornecedor", area: @area)
    @b = @project.cards.create!(title: "Implantar sistema", area: @area)
  end

  test "o navegador não se passa por origem de token" do
    sign_in_as users(:one)
    %w[ai mcp api].each_with_index do |via, i|
      c = @project.cards.create!(title: "Origem #{i}", area: @area)
      post card_links_path(c), params: { other_id: @a.id, kind: "relates" }, headers: { "X-Rumo-Via" => via }
      assert_nil c.activity_logs.find_by!(what: "link.created").via
    end
  end

  test "liga com tipo e folga, registra a origem e aparece no snapshot" do
    sign_in_as users(:one)
    assert_difference -> { CardLink.count } => 1 do
      post card_links_path(@b), params: { other_id: @a.id, kind: "blocked_by", dependency: "ss", lag_days: 3 }, headers: { "X-Rumo-Via" => "card" }
    end
    link = CardLink.last
    assert_equal [ @a, @b, "ss", 3 ], [ link.from_card, link.to_card, link.dependency, link.lag_days ]
    assert_equal "card", @b.activity_logs.find_by!(what: "link.created").via

    get project_path(@project)
    card = inertia_props["project"]["cards"].find { it["id"] == @b.id }
    assert_equal [ @a.id ], card["blockedBy"].map { it["id"] }
    assert_equal({ "kind" => "blocks", "out" => false, "type" => "ss", "lag" => 3 }, card["links"].first.slice("kind", "out", "type", "lag"))
  end

  test "ciclo volta como erro de validação" do
    @a.link_to!(@b, kind: "blocks")
    sign_in_as users(:one)
    assert_no_difference -> { CardLink.count } do
      post card_links_path(@b), params: { other_id: @a.id, kind: "blocks" }
    end
    assert_redirected_to root_path
  end

  test "leitor não liga nem remove" do
    link = @a.link_to!(@b, kind: "relates")
    sign_in_as users(:two)
    assert_no_difference -> { CardLink.count } do
      post card_links_path(@b), params: { other_id: @a.id, kind: "blocks" }
      delete card_link_path(link)
    end
  end

  test "outro projeto: só com acesso e edição nos dois" do
    other = build_project(admin: users(:two), leitor: users(:one))
    x = other.cards.create!(title: "Lá fora", area: other.areas.first)
    sign_in_as users(:one)
    assert_no_difference -> { CardLink.count } do
      post card_links_path(@a), params: { other_id: x.id, kind: "blocks" }
    end

    stranger = build_project(admin: users(:two))
    y = stranger.cards.create!(title: "Alheio", area: stranger.areas.first)
    post card_links_path(@a), params: { other_id: y.id, kind: "blocks" }
    assert_response :not_found

    other.memberships.find_by!(user: users(:one)).update!(role: "gestor")
    assert_difference -> { CardLink.count } => 1 do
      post card_links_path(@a), params: { other_id: x.id, kind: "blocks" }
    end
  end

  test "remove e registra nos dois cards" do
    link = @a.link_to!(@b, kind: "blocks")
    sign_in_as users(:one)
    assert_difference -> { CardLink.count } => -1 do
      delete card_link_path(link), headers: { "X-Rumo-Via" => "card" }
    end
    assert @a.activity_logs.exists?(what: "link.removed", via: "card")
    assert @b.activity_logs.exists?(what: "link.removed", via: "card")
  end
end
