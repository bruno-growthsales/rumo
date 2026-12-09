# SMTP da instância. Vale para todos os projetos, então quem decide é o admin do
# sistema (users.system_admin), não o papel num projeto.
class SmtpSettingsController < ApplicationController
  before_action { deny! unless Current.user.system_admin? }
  rate_limit to: 5, within: 10.minutes, only: :test, by: -> { Current.user.id }, with: -> { redirect_back_or_to root_path, alert: I18n.t("flash.rate_limited") }

  def update
    setting = SmtpSetting.instance
    if setting.change(params.permit(:address, :port, :username, :password, :remove_password, :authentication, :enable_starttls, :from_address), by: Current.user)
      redirect_back_or_to root_path, notice: t("flash.smtp_saved")
    else
      back_with_errors(setting)
    end
  end

  # Volta para as variáveis de ambiente (ou para nenhuma configuração).
  def destroy
    SmtpSetting.current&.destroy!
    redirect_back_or_to root_path, notice: t("flash.smtp_removed")
  end

  def test
    if (error = SmtpSetting.deliver_test(Current.user))
      redirect_back_or_to root_path, alert: t("flash.smtp_test_failed", error:)
    else
      redirect_back_or_to root_path, notice: t("flash.smtp_test_sent", email: Current.user.email_address)
    end
  end
end
