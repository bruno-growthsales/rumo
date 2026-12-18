require "test_helper"

# "Todos os projetos": só os projetos em que a pessoa é membro aceito, com o modo ICE
# e as permissões de cada projeto em cada card.
class AllProjectsTest < ActionDispatch::IntegrationTest
  setup do
    @mine = build_project(admin: users(:one))
    @mine.update!(name: "Financeiro")
    @other = build_project(admin: users(:two), leitor: users(:one))
    @other.update!(name: "Produto", ice_mode: "produto")
    @alien = build_project(admin: users(:two))
    @alien.update!(name: "Alheio")
    @invited = build_project(admin: users(:two))
    @invited.update!(name: "Convite")
    @invited.memberships.create!(user: users(:one), role: "gestor")
    @card = @mine.cards.create!(title: "Boletos vencem", area: @mine.areas.first)
    @reading = @other.cards.create!(title: "Cadastro confuso", area: @other.areas.first)
    @secret = @alien.cards.create!(title: "Segredo alheio", area: @alien.areas.first)
    @pending = @invited.cards.create!(title: "Antes de aceitar", area: @invited.areas.first)
  end

  test "junta só os projetos em que a pessoa é membro aceito" do
    sign_in_as users(:one)
    get all_projects_path
    assert_response :success
    project = inertia_props["project"]
    assert project["all"]
    assert_equal [ "Financeiro", "Produto" ], project["projects"].map { |p| p["name"] }
    assert_equal [ "Boletos vencem", "Cadastro confuso" ].sort, project["cards"].map { |c| c["title"] }.sort
    assert_not_includes response.body, "Segredo alheio"
    assert_not_includes response.body, "Antes de aceitar"
    assert_equal (@mine.areas.ids + @other.areas.ids).sort, project["areas"].map { |a| a["id"] }.sort
    assert_equal [ "one@example.com", "two@example.com" ], project["members"].map { |m| m["email"] }.sort
  end

  test "cada card leva o projeto, o modo ICE e as permissões do projeto dele" do
    sign_in_as users(:one)
    get all_projects_path("decidir")
    assert_equal "decidir", inertia_props["view"]
    project = inertia_props["project"]
    scopes = project["projects"].index_by { |p| p["id"] }
    assert_equal "media", scopes[@mine.id]["iceMode"]
    assert_equal "produto", scopes[@other.id]["iceMode"]
    assert scopes[@mine.id]["permission"]["canMove"]
    assert_not scopes[@other.id]["permission"]["canCreate"]
    cards = project["cards"].index_by { |c| c["id"] }
    assert_equal @other.id, cards[@reading.id]["projectId"]
    assert cards[@card.id]["canEdit"]
    assert_not cards[@reading.id]["canEdit"]
    # A tela toda: cria e move porque pode em algum projeto; ordem manual nunca.
    assert_equal({ "role" => nil, "admin" => false, "manager" => false, "canCreate" => true, "canMove" => true, "canCancel" => false }, inertia_props["permission"])
  end

  test "assina o canal de cada projeto exibido" do
    sign_in_as users(:one)
    get all_projects_path
    listeners = inertia_page["liveProps"]["project"]["listeners"]
    names = listeners.map { |l| InertiaRails::LiveStream.verified(l["channel"]["name"]) }
    assert_equal [ @mine, @other ].map { |p| "inertia:#{p.to_gid_param}" }.sort, names.sort
  end

  test "histórico só abre card de projeto da pessoa" do
    sign_in_as users(:one)
    get all_projects_path(card: @secret.id), headers: inertia_partial("history")
    assert_equal({ "logs" => [], "comments" => [] }, response.parsed_body["props"]["history"])
    get all_projects_path(card: @card.id), headers: inertia_partial("history")
    assert_not_empty response.parsed_body["props"]["history"]["logs"]
  end

  test "sem projetos vai para criar um" do
    outsider = User.create!(name: "Fora", email_address: "fora@example.com", password: "password123")
    sign_in_as outsider
    get all_projects_path
    assert_redirected_to new_project_path
  end

  test "problema criado em Todos os projetos nasce no projeto escolhido e volta para lá" do
    sign_in_as users(:one)
    post project_cards_path(@mine), params: { title: "Notas atrasam", back: "todos" }, headers: { "X-Rumo-Via" => "new_problem" }
    card = @mine.cards.find_by!(title: "Notas atrasam")
    assert_redirected_to all_projects_path(card: card.id)
    # Leitor no outro projeto: a Permission dele barra, mesmo vindo de "Todos os projetos".
    assert_no_difference -> { Card.count } do
      post project_cards_path(@other), params: { title: "Não pode", back: "todos" }
    end
  end

  test "ação num card continua passando pela permissão do projeto dele" do
    sign_in_as users(:one)
    patch card_path(@reading), params: { title: "Mudado" }, headers: { "X-Rumo-Via" => "board", "Referer" => all_projects_url }
    assert_redirected_to all_projects_url
    assert_equal "Cadastro confuso", @reading.reload.title
  end

  private
    def inertia_partial(prop)
      { "X-Inertia" => "true", "X-Inertia-Version" => ViteRuby.digest, "X-Inertia-Partial-Component" => "projects/show", "X-Inertia-Partial-Data" => prop }
    end

  test "escolhe quais projetos juntar e guarda a escolha" do
    sign_in_as users(:one)
    get all_projects_path(p: @other.id.to_s)
    assert_redirected_to all_projects_path
    follow_redirect!
    project = inertia_props["project"]
    assert_equal [ "Produto" ], project["projects"].map { |p| p["name"] }
    assert_equal [ @other.id ], inertia_props["combined"]
    assert_equal "Produto", project["name"]
    # Sem ?p, vale a última escolha; projeto alheio na lista é ignorado.
    get all_projects_path("fazer")
    assert_equal [ @other.id ], inertia_props["combined"]
    get all_projects_path(p: "#{@alien.id},#{@mine.id}")
    follow_redirect!
    assert_equal [ "Financeiro" ], inertia_props["project"]["projects"].map { |p| p["name"] }
    get all_projects_path(p: "")
    follow_redirect!
    assert_equal [], inertia_props["combined"]
    assert_equal 2, inertia_props["project"]["projects"].size
  end
end
