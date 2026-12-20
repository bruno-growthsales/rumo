require "test_helper"

class WeeklyDigestJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    as users(:one)
    @card = planned_card(@project)
    @card.move_to!(2)
    Current.reset
    @monday = Date.current.beginning_of_week
  end

  test "manda uma vez por semana para quem tem algo, nunca duas" do
    assert_emails(1) { WeeklyDigestJob.perform_now(today: @monday) }
    assert_equal @monday, users(:one).reload.weekly_digest_on
    assert_nil users(:two).reload.weekly_digest_on, "Caio não tem nada na semana"
    assert_no_emails { WeeklyDigestJob.perform_now(today: @monday) }
    assert_no_emails { WeeklyDigestJob.perform_now(today: @monday + 2) }
    assert_emails(1) { WeeklyDigestJob.perform_now(today: @monday + 7) }
    assert_equal @monday + 7, users(:one).reload.weekly_digest_on
  end

  test "respeita a preferência de e-mail" do
    users(:one).notification_preferences.create!(kind: "weekly_digest", bell: false, mail: false)
    assert_no_emails { WeeklyDigestJob.perform_now(today: @monday) }
  end

  test "sem SMTP configurado não falha nem marca a semana" do
    previous = ActionMailer::Base.delivery_method
    ActionMailer::Base.delivery_method = :smtp
    with_env("SMTP_ADDRESS" => nil) do
      assert_no_emails { WeeklyDigestJob.perform_now(today: @monday) }
    end
    assert_nil users(:one).reload.weekly_digest_on
  ensure
    ActionMailer::Base.delivery_method = previous
  end

  test "falha no envio desfaz a marca para tentar de novo" do
    WeeklyDigestMailer.singleton_class.define_method(:weekly) { |*, **| raise Net::SMTPServerBusy, "busy" }
    assert_nothing_raised { WeeklyDigestJob.perform_now(today: @monday) }
    assert_nil users(:one).reload.weekly_digest_on
  ensure
    WeeklyDigestMailer.singleton_class.remove_method(:weekly)
  end

  private
    def with_env(vars)
      old = vars.keys.index_with { ENV[it] }
      vars.each { |k, v| ENV[k] = v }
      yield
    ensure
      old.each { |k, v| ENV[k] = v }
    end
end
