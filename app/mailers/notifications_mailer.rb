class NotificationsMailer < ApplicationMailer
  def deadlines(user, items)
    @user = user
    @items = items
    I18n.with_locale(user.locale.presence || I18n.default_locale) do
      mail subject: t("mailer.deadlines.subject", count: items.size), to: user.email_address
    end
  end
end
