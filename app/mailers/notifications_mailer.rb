class NotificationsMailer < ApplicationMailer
  def deadlines(user, items)
    @user = user
    @items = items
    I18n.with_locale(user.locale.presence || I18n.default_locale) do
      mail subject: t("mailer.deadlines.subject", count: items.size), to: user.email_address
    end
  end

  # Aviso para quem já tinha conta e foi colocado num projeto por outra pessoa
  def added(user, project, inviter)
    @user = user
    @project = project
    @inviter = inviter
    I18n.with_locale(user.locale.presence || I18n.default_locale) do
      mail subject: t("mailer.added.subject", project: project.name), to: user.email_address
    end
  end
end
