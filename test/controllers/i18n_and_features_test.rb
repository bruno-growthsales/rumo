require "test_helper"

class I18nAndFeaturesTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    Current.reset
  end

  test "idioma do navegador quando a pessoa não escolheu" do
    get new_session_path, headers: { "Accept-Language" => "es-AR,es;q=0.9" }
    assert_includes response.body, %("locale":"es")
    assert_includes response.body, %(<html lang="es">)
  end

  test "idioma escolhido no perfil vale mais que o navegador" do
    sign_in_as users(:one)
    patch profile_path, params: { locale: "en" }
    assert_equal "en", users(:one).reload.locale
    post move_card_path(@card), params: { stage: 0 }, headers: { "Accept-Language" => "pt-BR" }
    assert_equal "Moved to Idea", flash[:notice]
  end

  test "comentário com menção" do
    sign_in_as users(:one)
    post card_comments_path(@card), params: { body: "@Caio Lima olha isso" }
    assert_equal [ users(:two).id ], @card.comments.last.mentioned_user_ids
  end

  test "só o autor apaga o comentário" do
    comment = @card.comments.create!(user: users(:one), body: "meu")
    sign_in_as users(:two)
    delete comment_path(comment)
    assert_response :not_found
  end

  test "busca encontra cards e comentários só dos projetos da pessoa" do
    @card.comments.create!(user: users(:one), body: "integração com o ERP")
    alheio = Project.create_from_template!(name: "Alheio", template: "blank", admin: User.create!(name: "Fora", email_address: "fora@example.com", password: "password123"))
    alheio.cards.create!(title: "Pedidos secretos", area: alheio.areas.first)
    sign_in_as users(:one)
    get search_path, params: { q: "pedidos" }, as: :json
    titles = response.parsed_body.map { _1["text"] }
    assert_includes titles, "Pedidos se perdem"
    assert_not_includes titles, "Pedidos secretos"
    get search_path, params: { q: "erp" }, as: :json
    assert_equal [ "comment" ], response.parsed_body.map { _1["type"] }
  end

  test "importar CSV e baixar o modelo" do
    sign_in_as users(:one)
    file = Rack::Test::UploadedFile.new(StringIO.new("problema,ideia,impacto,confiança,facilidade\nNovo,Ideia,8,8,8\n"), "text/csv", original_filename: "ice.csv")
    assert_difference -> { @project.cards.count } => 1 do
      post project_import_path(@project), params: { file: }
    end
    get template_project_import_path(@project)
    assert_includes response.body, "problema"
  end

  test "exportar histórico só para administrador" do
    sign_in_as users(:two)
    get project_activity_export_path(@project)
    assert_redirected_to root_path
    sign_in_as users(:one)
    get project_activity_export_path(@project)
    assert ActivityExport.verify(response.parsed_body).first
  end

  test "salvar etapas e colunas do quadro" do
    sign_in_as users(:one)
    patch "/projects/#{@project.id}", params: { board: { stages: [ { name: "Fila", color: "azul" } ], list_columns: %w[etapa ice] } }
    assert_equal "Fila", @project.reload.stage_name(0)
    assert_equal %w[etapa ice], @project.list_columns
  end

  test "renomeia e reordena as colunas da lista" do
    sign_in_as users(:one)
    patch "/projects/#{@project.id}", params: { board: { list_columns: %w[due etapa], column_names: { due: "Entrega", etapa: "" } } }, as: :json
    @project.reload
    assert_equal %w[due etapa], @project.list_columns
    assert_equal({ "due" => "Entrega" }, @project.column_names)

    # Nome vazio volta para a tradução padrão
    patch "/projects/#{@project.id}", params: { board: { column_names: { due: "" } } }, as: :json
    assert_equal({}, @project.reload.column_names)
  end

  test "só administrador muda as colunas da lista" do
    sign_in_as users(:two)
    patch "/projects/#{@project.id}", params: { board: { list_columns: %w[ice], column_names: { ice: "Nota" } } }, as: :json
    assert_redirected_to root_path
    assert_equal Project::DEFAULT_LIST_COLUMNS, @project.reload.list_columns
    assert_equal({}, @project.column_names)
  end

  test "manifest do PWA" do
    get pwa_manifest_path(format: :json)
    assert_equal "Rumo", response.parsed_body["name"]
  end
end
