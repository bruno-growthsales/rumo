class SystemMailer < ApplicationMailer
  # E-mail de teste do SMTP: enviado na hora e com erro à mostra, para a tela dizer o que falhou.
  def smtp_test(user)
    @user = user
    I18n.with_locale(user.locale.presence || I18n.default_locale) do
      mail subject: t("mailer.smtp_test.subject"), to: user.email_address
    end
  end

  after_action { mail.raise_delivery_errors = true }
end
