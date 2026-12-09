require "test_helper"

class MembershipsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one))
    sign_in_as users(:one)
  end

  test "quem não tem conta ganha conta, convite pendente e o e-mail para criar a senha" do
    assert_difference -> { User.count } => 1, -> { @project.invitations.count } => 1 do
      post project_memberships_path(@project), params: { email: "Nova@Example.com ", name: "Nova" }
    end
    user = User.find_by!(email_address: "nova@example.com")
    invitation = @project.invitations.find_by!(user:)
    assert invitation.pending?
    assert_equal users(:one), invitation.invited_by
    assert_not @project.users.include?(user)
    assert_enqueued_email_with PasswordsMailer, :invite, args: [ user, @project, users(:one) ]
    assert_equal I18n.t("flash.member_added", email: "nova@example.com", locale: :"pt-BR"), flash[:notice]
  end

  test "quem já tem conta não entra calado: fica pendente e recebe o convite" do
    assert_no_difference -> { User.count } do
      post project_memberships_path(@project), params: { email: "two@example.com", role: "gestor" }
    end
    invitation = @project.invitations.find_by!(user: users(:two))
    assert_equal "gestor", invitation.role
    assert_not @project.memberships.exists?(user: users(:two))
    assert_enqueued_email_with NotificationsMailer, :invited, args: [ users(:two), @project, users(:one) ]
  end

  test "a resposta é a mesma com ou sem conta, sem revelar o nome" do
    post project_memberships_path(@project), params: { email: "two@example.com" }
    existing = [ response.status, response.location, flash[:notice] ]
    post project_memberships_path(@project), params: { email: "ninguem@example.com" }
    missing = [ response.status, response.location, flash[:notice] ]

    assert_equal existing.first(2), missing.first(2)
    assert_equal existing.last.sub("two@example.com", "ninguem@example.com"), missing.last
    assert_no_match users(:two).name, existing.last
  end

  test "convites pendentes aparecem nas configurações só com e-mail e tipo, iguais com ou sem conta" do
    users(:two).update!(job: "Diretor secreto", color: "verde")
    post project_memberships_path(@project), params: { email: "two@example.com", role: "gestor" }
    post project_memberships_path(@project), params: { email: "ninguem@example.com", name: "Fulano Digitado", role: "gestor" }

    get settings_path(@project, tab: "usuarios")
    project = inertia_props["project"]
    assert_equal [ "one@example.com" ], project["members"].map { |m| m["email"] }
    pending = project["invitations"]
    assert_equal [ "two@example.com", "ninguem@example.com" ], pending.map { |i| i["email"] }
    assert_equal [ %w[email id role] ], pending.map { |i| i.keys.sort }.uniq
    [ users(:two).name, "Diretor secreto", "Fulano Digitado", users(:two).initials ].each do |leak|
      assert_not_includes project.to_json, leak
    end
  end

  test "convidar quem já está no projeto ou já foi convidado dá erro de validação" do
    post project_memberships_path(@project), params: { email: "two@example.com" }
    assert_no_difference -> { Membership.count } do
      post project_memberships_path(@project), params: { email: "two@example.com" }
      post project_memberships_path(@project), params: { email: "one@example.com" }
    end
    assert session[:inertia_errors].with_indifferent_access.key?(:user_id)
  end

  test "administrador cancela convite pendente" do
    post project_memberships_path(@project), params: { email: "two@example.com" }
    invitation = @project.invitations.last
    assert_difference -> { Membership.count } => -1 do
      delete project_membership_path(@project, invitation)
    end
    assert_equal I18n.t("flash.invitation_canceled", locale: :"pt-BR"), flash[:notice]
  end

  test "quem não é administrador não cancela convite" do
    viewer = User.create!(name: "Gil Gestor", email_address: "gil@example.com", password: "password123")
    @project.memberships.create!(user: viewer, role: "gestor", accepted_at: Time.current)
    invitation = @project.invitations.create!(user: users(:two), role: "colaborador", invited_by: users(:one))
    sign_in_as viewer
    assert_no_difference -> { Membership.count } do
      delete project_membership_path(@project, invitation)
    end
    assert_equal I18n.t("flash.denied", locale: :"pt-BR"), flash[:alert]
  end

  test "não cancela convite de outro projeto" do
    other = Project.create_from_template!(name: "Outro", template: "blank", admin: users(:two))
    invitation = other.invitations.create!(user: User.create!(name: "X", email_address: "x@example.com", password: "password123"), role: "leitor")
    assert_no_difference -> { Membership.count } do
      delete project_membership_path(@project, invitation)
    end
    assert_response :not_found
  end

  test "o último administrador não é removido" do
    delete project_membership_path(@project, @project.memberships.find_by!(user: users(:one)))
    assert_equal I18n.t("flash.last_admin", locale: :"pt-BR"), flash[:alert]
    assert @project.memberships.exists?(user: users(:one))
  end

  test "convites têm limite por pessoa" do
    # O cache de teste é :null_store; troca a contagem por uma memória de verdade só aqui
    memory = ActiveSupport::Cache::MemoryStore.new
    store = MembershipsController.cache_store
    store.define_singleton_method(:increment) { |*args, **opts| memory.increment(*args, **opts) }

    20.times { |i| post project_memberships_path(@project), params: { email: "p#{i}@example.com" } }
    assert_nil flash[:alert]

    assert_no_difference -> { User.count } do
      post project_memberships_path(@project), params: { email: "extra@example.com" }
    end
    assert_equal I18n.t("flash.invites_limited", locale: :"pt-BR"), flash[:alert]
    assert_enqueued_emails 20
  ensure
    store&.singleton_class&.remove_method(:increment)
  end
end
