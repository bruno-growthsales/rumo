require "test_helper"

# 5 Porquês pela interface: quem edita o card edita os porquês; leitor só vê.
class WhysControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), leitor: users(:two))
    @card = @project.cards.create!(title: "Pedidos se perdem", area: @project.areas.first)
  end

  test "cria, edita, marca e remove com origem card no histórico" do
    sign_in_as users(:one)
    headers = { "X-Rumo-Via" => "card" }
    post card_whys_path(@card), params: { body: "Ninguém confere a caixa" }, headers: headers
    post card_whys_path(@card), params: { body: "Não há dono do canal" }, headers: headers
    first, second = @card.whys.reload.to_a
    patch why_path(first), params: { body: "Ninguém confere a caixa de entrada" }, headers: headers
    post root_why_path(first), params: { root: true }, headers: headers
    assert_equal "Ninguém confere a caixa de entrada", @card.reload.root_cause
    delete why_path(second), headers: headers
    assert_equal [ first.id ], @card.whys.reload.map(&:id)
    logs = @card.activity_logs.where("what LIKE 'why.%' OR what = 'field.root_cause'")
    assert_equal %w[why.added why.added why.changed field.root_cause why.removed], logs.order(:seq).map(&:what)
    assert_equal [ "card" ], logs.map(&:via).uniq
    assert @project.activity_intact?
  end

  test "o sexto volta com erro" do
    sign_in_as users(:one)
    5.times { |i| post card_whys_path(@card), params: { body: "Motivo #{i}" } }
    post card_whys_path(@card), params: { body: "Sexto" }
    assert_response :redirect
    assert_equal 5, @card.whys.count
  end

  test "leitor não mexe nos porquês" do
    Current.session = users(:one).sessions.create!
    why = @card.add_why!("Ninguém confere")
    Current.reset
    sign_in_as users(:two)
    post card_whys_path(@card), params: { body: "Outro" }
    patch why_path(why), params: { body: "Mudado" }
    post root_why_path(why)
    delete why_path(why)
    assert_equal [ "Ninguém confere" ], @card.whys.reload.map(&:body)
    assert_not why.reload.root
  end

  test "porquê de projeto alheio não é encontrado" do
    alien = build_project(admin: users(:two))
    card = alien.cards.create!(title: "Segredo", area: alien.areas.first)
    Current.session = users(:two).sessions.create!
    why = card.add_why!("Segredo")
    Current.reset
    sign_in_as users(:one)
    patch why_path(why), params: { body: "Mudado" }
    assert_response :not_found
  end

  test "opção de exigir causa raiz só com quem administra o projeto" do
    sign_in_as users(:two)
    patch "/projects/#{@project.id}", params: { require_root_cause: "1" }
    assert_not @project.reload.require_root_cause
    sign_in_as users(:one)
    patch "/projects/#{@project.id}", params: { require_root_cause: "1" }
    assert @project.reload.require_root_cause
    get settings_path(@project, "projeto")
    assert inertia_props["project"]["requireRootCause"]
  end
end
