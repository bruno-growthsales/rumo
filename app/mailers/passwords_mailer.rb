class PasswordsMailer < ApplicationMailer
  def reset(user)
    @user = user
    I18n.with_locale(user.locale.presence || I18n.default_locale) do
      mail subject: t("mailer.reset.subject"), to: user.email_address
    end
  end

  # Conta criada pelo convite: define a senha e depois aceita o convite no Rumo
  def invite(user, project, inviter)
    @user = user
    @project = project
    @inviter = inviter
    I18n.with_locale(user.locale.presence || I18n.default_locale) do
      mail subject: t("mailer.invite.subject", project: project.name), to: user.email_address
    end
  end
end
