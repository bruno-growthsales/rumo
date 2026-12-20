# Resumo semanal por e-mail (segunda de manhã), para quem acompanha o Rumo sem o Claude.
class WeeklyDigestMailer < ApplicationMailer
  helper WeeklyDigestHelper

  def weekly(user, today: Date.current)
    @user = user
    I18n.with_locale(user.locale.presence || I18n.default_locale) do
      @digest = WeeklyDigest.new(user, today:, base_url: root_url.chomp("/"))
      @settings_url = (project = user.projects.order(:id).first) && settings_url(project, tab: "avisos")
      mail subject: t("mailer.weekly.subject", range: Fmt.range(@digest.since, @digest.today)), to: user.email_address
    end
  end
end
