require "test_helper"

class OwnMembershipsControllerTest < ActionDispatch::IntegrationTest
  setup { @project = build_project(admin: users(:one), leitor: users(:two)) }

  test "membro sai do projeto e volta para a raiz" do
    sign_in_as users(:two)
    assert_difference -> { @project.memberships.count } => -1 do
      delete project_own_membership_path(@project)
    end
    assert_redirected_to root_path
    assert_equal I18n.t("flash.left_project", project: @project.name, locale: :"pt-BR"), flash[:notice]
    get project_path(@project)
    assert_response :not_found
  end

  test "o último administrador não sai" do
    sign_in_as users(:one)
    assert_no_difference -> { @project.memberships.count } do
      delete project_own_membership_path(@project)
    end
    assert_equal I18n.t("flash.last_admin", locale: :"pt-BR"), flash[:alert]
  end

  test "administrador sai se houver outro" do
    users(:two).memberships.find_by!(project: @project).update!(role: "admin")
    sign_in_as users(:one)
    delete project_own_membership_path(@project)
    assert_redirected_to root_path
    assert_not @project.memberships.exists?(user: users(:one))
  end

  test "convite pendente não serve para sair de projeto" do
    outsider = User.create!(name: "Fora", email_address: "fora@example.com", password: "password123")
    @project.invitations.create!(user: outsider, role: "leitor")
    sign_in_as outsider
    assert_no_difference -> { Membership.count } do
      delete project_own_membership_path(@project)
    end
    assert_response :not_found
  end
end
