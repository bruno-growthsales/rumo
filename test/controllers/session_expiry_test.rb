require "test_helper"

class SessionExpiryTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @project = build_project(admin: @user)
  end

  test "login grava cookie que vence em 30 dias, não permanente" do
    post session_path, params: { email_address: @user.email_address, password: "password" }
    cookie = response.headers["Set-Cookie"].to_s
    assert_match(/session_id=/, cookie)
    expires = Time.httpdate(cookie[/expires=([^;]+)/i, 1])
    assert_in_delta 30.days.from_now, expires, 1.minute
  end

  test "sessão sem uso há mais de 30 dias não vale" do
    sign_in_as @user
    Current.session.update_column(:updated_at, 31.days.ago)
    get settings_path(@project)
    assert_redirected_to new_session_path
  end

  test "uso renova a sessão no máximo uma vez por dia" do
    sign_in_as @user
    session_record = Current.session

    get settings_path(@project)
    assert_response :success
    assert_nil response.headers["Set-Cookie"].to_s[/session_id=/], "sessão nova não regrava o cookie"

    session_record.update_column(:updated_at, 2.days.ago)
    get settings_path(@project)
    assert_response :success
    assert_in_delta Time.current, session_record.reload.updated_at, 1.minute
    assert_match(/session_id=/, response.headers["Set-Cookie"].to_s)
  end

  test "sessão com 29 dias ainda vale e volta a contar" do
    sign_in_as @user
    Current.session.update_column(:updated_at, 29.days.ago)
    get settings_path(@project)
    assert_response :success
    assert_operator Current.session.reload.updated_at, :>, 1.minute.ago
  end

  test "rotina apaga só as sessões vencidas" do
    old = @user.sessions.create!
    old.update_column(:updated_at, 31.days.ago)
    fresh = @user.sessions.create!
    ExpiredSessionsCleanupJob.perform_now
    assert_not Session.exists?(old.id)
    assert Session.exists?(fresh.id)
  end

  test "rotina está agendada em produção" do
    jobs = YAML.load_file(Rails.root.join("config/recurring.yml")).fetch("production").values
    assert_includes jobs.map { it["class"] }, "ExpiredSessionsCleanupJob"
  end
end
