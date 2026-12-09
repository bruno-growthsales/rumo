require "test_helper"

class MembershipTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one))
    as users(:one)
    @card = planned_card(@project)
    @invitation = @project.invitations.create!(user: users(:two), role: "colaborador", invited_by: users(:one))
  end

  test "convite nasce pendente e aceitar vira membro" do
    assert @invitation.pending?
    assert_includes Membership.pending, @invitation
    assert_not_includes Membership.accepted, @invitation

    @invitation.accept!
    assert_not @invitation.pending?
    assert_includes Membership.accepted, @invitation
    assert_includes @project.reload.users, users(:two)
  end

  test "quem cria o projeto já entra aceito como administrador" do
    owner = @project.memberships.find_by!(user: users(:one))
    assert owner.admin?
    assert_not owner.pending?
  end

  test "não se convida duas vezes nem quem já é membro" do
    assert_not @project.invitations.new(user: users(:two), role: "leitor").valid?
    assert_not @project.invitations.new(user: users(:one), role: "leitor").valid?
  end

  test "convite pendente não dá acesso, papel, nem aparece entre as pessoas" do
    assert_not_includes users(:two).projects, @project
    assert_equal [ @invitation ], users(:two).invitations.to_a
    assert_not_includes @project.users, users(:two)
    assert_nil users(:two).role_in(@project)
    assert_not Permission.new(users(:two), @project).member?
    assert_not_includes ProjectSnapshot.new(@project, users(:one)).members.map { |m| m[:id] }, users(:two).id
  end

  test "convidado pendente não é mencionado, nem responsável, nem recebe avisos" do
    comment = @card.comments.create!(user: users(:one), body: "@Caio Lima veja")
    assert_empty comment.mentioned_user_ids

    assert_not @card.update(owner: users(:two))
    assert @card.errors.of_kind?(:owner, :not_member)

    @card.solutions.first.update_columns(due_on: Date.current + 1)
    Assignment.create!(assignable: @card.solutions.first, user: users(:two))
    assert_empty Notifications.new(users(:two), users(:two).projects).all
  end

  test "último administrador aceito é protegido; convite de administrador não conta" do
    owner = @project.memberships.find_by!(user: users(:one))
    assert owner.last_admin?
    @invitation.update!(role: "admin")
    assert owner.reload.last_admin?
    assert_not @invitation.last_admin?
    assert_not owner.update(role: "leitor")
  end

  test "apagar a pessoa apaga seus convites; apagar quem convidou mantém o convite" do
    stranger = User.create!(name: "Quem Convidou", email_address: "q@example.com", password: "password123")
    @invitation.update!(invited_by: stranger)
    stranger.destroy!
    assert_nil @invitation.reload.invited_by_id

    assert_difference -> { Membership.count } => -1 do
      users(:two).destroy!
    end
  end
end
