require "test_helper"

# GET /projects/:id/cards/similar: só para membros do projeto, em JSON.
class CardsSimilarTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), leitor: users(:two))
    @card = @project.cards.create!(title: "Boletos vencem sem nenhum aviso", area: @project.areas.first)
  end

  test "membro (até leitor) vê os parecidos, com etapa" do
    sign_in_as users(:two)
    get similar_project_cards_path(@project), params: { q: "Boletos vencem sem aviso" }, as: :json
    assert_response :success
    hit = response.parsed_body.sole
    assert_equal [ @card.id, @card.title, 0, @project.id ], hit.values_at("id", "title", "stage", "projectId")
    assert_equal @card.stage_name, hit["stageName"]
  end

  test "except tira o card da lista" do
    sign_in_as users(:one)
    get similar_project_cards_path(@project), params: { q: "Boletos vencem sem aviso", except: @card.id }, as: :json
    assert_equal [], response.parsed_body
  end

  test "quem não é do projeto não vê nada" do
    outsider = User.create!(name: "Fora", email_address: "fora@example.com", password: "password123")
    sign_in_as outsider
    get similar_project_cards_path(@project), params: { q: "Boletos vencem sem aviso" }, as: :json
    assert_response :not_found
  end

  test "sem login não entra" do
    get similar_project_cards_path(@project), params: { q: "Boletos vencem sem aviso" }, as: :json
    assert_response :redirect
  end
end
