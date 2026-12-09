require "test_helper"

class MembershipsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one))
    sign_in_as users(:one)
  end

  test "quem não tem conta recebe o convite para criar a senha" do
    assert_difference -> { User.count } => 1, -> { @project.memberships.count } => 1 do
      post project_memberships_path(@project), params: { email: "nova@example.com", name: "Nova" }
    end
    user = User.find_by!(email_address: "nova@example.com")
    assert_enqueued_email_with PasswordsMailer, :invite, args: [ user, @project ]
    assert_equal I18n.t("flash.member_added", email: "nova@example.com", locale: :"pt-BR"), flash[:notice]
  end

  test "quem já tem conta é avisado de quem o adicionou" do
    assert_no_difference -> { User.count } do
      post project_memberships_path(@project), params: { email: "two@example.com" }
    end
    assert @project.memberships.exists?(user: users(:two))
    assert_enqueued_email_with NotificationsMailer, :added, args: [ users(:two), @project, users(:one) ]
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
