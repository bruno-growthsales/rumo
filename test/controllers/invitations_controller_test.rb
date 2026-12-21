require "test_helper"

class InvitationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    Current.reset
    @invitation = @project.invitations.create!(user: users(:two), role: "colaborador", invited_by: users(:one))
    sign_in_as users(:two)
  end

  test "convidado não abre o projeto antes de aceitar" do
    get project_path(@project)
    assert_response :not_found
    get settings_path(@project)
    assert_response :not_found
    patch card_path(@card), params: { title: "Invadido" }
    assert_response :not_found
    assert_equal "Pedidos se perdem", @card.reload.title
  end

  test "sem projeto aceito, a raiz leva ao novo projeto, que mostra o convite sem dados dos membros" do
    get root_path
    assert_redirected_to new_project_path
    get new_project_path
    assert_equal [ { "id" => @invitation.id, "projectName" => @project.name, "inviterName" => "Ana Souza" } ], inertia_props["invitations"]
    assert_equal [], inertia_props["projects"]
    assert_equal 0, inertia_props["unreadNotifications"]
  end

  test "aceitar dá acesso e leva ao quadro" do
    post accept_invitation_path(@invitation)
    assert_redirected_to project_path(@project)
    assert_equal I18n.t("flash.invitation_accepted", project: @project.name, locale: :"pt-BR"), flash[:notice]
    assert_not @invitation.reload.pending?
    follow_redirect!
    assert_response :success
    assert_empty inertia_props["invitations"]
    assert_includes inertia_props["project"]["members"].map { |m| m["email"] }, "two@example.com"
  end

  test "recusar apaga o convite" do
    assert_difference -> { Membership.count } => -1 do
      post decline_invitation_path(@invitation)
    end
    assert_redirected_to root_path
    assert_equal I18n.t("flash.invitation_declined", locale: :"pt-BR"), flash[:notice]
    get project_path(@project)
    assert_response :not_found
  end

  test "não aceita convite de outra pessoa nem membro já aceito" do
    sign_in_as users(:one)
    post accept_invitation_path(@invitation)
    assert_response :not_found
    post accept_invitation_path(@project.memberships.find_by!(user: users(:one)))
    assert_response :not_found
    assert @invitation.reload.pending?
  end
end
