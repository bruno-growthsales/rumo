class PasswordsMailer < ApplicationMailer
  def reset(user)
    @user = user
    I18n.with_locale(user.locale.presence || I18n.default_locale) do
      mail subject: t("mailer.reset.subject"), to: user.email_address
    end
  end

  def invite(user, project)
    @user = user
    @project = project
    I18n.with_locale(user.locale.presence || I18n.default_locale) do
      mail subject: t("mailer.invite.subject", project: project.name), to: user.email_address
    end
  end
end
