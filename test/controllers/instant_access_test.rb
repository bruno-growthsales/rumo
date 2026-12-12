require "test_helper"

# E-mail desligado: quem tem a permissão dá acesso na hora, com senha provisória.
class InstantAccessTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one))
    users(:one).update!(instant_invite: true)
    sign_in_as users(:one)
  end

  test "conta nova entra no projeto com senha provisória e sem e-mail" do
    assert_no_enqueued_emails do
      post project_memberships_path(@project), params: { email: "nova@example.com", name: "Nova", role: "gestor", instant: "1" }
    end
    user = User.find_by!(email_address: "nova@example.com")
    assert_equal "gestor", @project.memberships.find_by!(user:).role
    password = flash.inertia[:access][:password]
    assert_match(/\A\w{4}-\w{4}-\w{4}\z/, password)
    assert User.authenticate_by(email_address: "nova@example.com", password:)
  end

  test "conta que já existe entra no projeto sem trocar a senha" do
    post project_memberships_path(@project), params: { email: "two@example.com", instant: "1" }
    assert @project.users.include?(users(:two))
    assert_nil flash.inertia[:access]
    assert User.authenticate_by(email_address: "two@example.com", password: "password")
  end

  test "convite pendente de conta nunca usada é ativado com senha provisória" do
    post project_memberships_path(@project), params: { email: "nova@example.com" }
    invitation = @project.invitations.sole

    post activate_project_membership_path(@project, invitation)
    assert invitation.reload.accepted_at
    assert User.authenticate_by(email_address: "nova@example.com", password: flash.inertia[:access][:password])
  end

  test "quem já criou a senha pelo link do convite não tem a senha trocada" do
    post project_memberships_path(@project), params: { email: "nova@example.com" }
    user = User.find_by!(email_address: "nova@example.com")
    user.update!(password: "minha-senha-1")

    post activate_project_membership_path(@project, @project.invitations.sole)
    assert @project.users.include?(user)
    assert_nil flash.inertia[:access]
    assert User.authenticate_by(email_address: "nova@example.com", password: "minha-senha-1")
  end

  test "conta com convite de outro projeto não ganha senha provisória" do
    post project_memberships_path(@project), params: { email: "nova@example.com" }
    user = User.find_by!(email_address: "nova@example.com")
    build_project(admin: users(:two)).invitations.create!(user:, role: "colaborador")

    post activate_project_membership_path(@project, @project.invitations.sole)
    assert @project.users.include?(user)
    assert_nil flash.inertia[:access]
    assert user.reload.invite_password?
  end

  test "sem a permissão, o convite segue pendente com e-mail e não há ativação" do
    users(:one).update!(instant_invite: false)
    post project_memberships_path(@project), params: { email: "nova@example.com", instant: "1" }
    invitation = @project.invitations.sole
    assert_enqueued_email_with PasswordsMailer, :invite, args: [ invitation.user, @project, users(:one) ]

    post activate_project_membership_path(@project, invitation)
    assert invitation.reload.pending?
    assert_equal I18n.t("flash.denied", locale: :"pt-BR"), flash[:alert]
  end

  test "a permissão vale só para administrador do projeto" do
    other = build_project(admin: users(:two))
    other.memberships.create!(user: users(:one), role: "gestor", accepted_at: Time.current)
    post project_memberships_path(other), params: { email: "nova@example.com", instant: "1" }
    assert_not User.exists?(email_address: "nova@example.com")
  end
end
