# IA da instância (provedor, chaves e modelos). Vale para todos os projetos, então quem
# decide é o admin do sistema (users.system_admin), não o papel num projeto.
# As chaves só entram: nenhuma resposta daqui devolve o valor salvo.
class AiSettingsController < ApplicationController
  before_action { deny! unless Current.user.system_admin? }
  rate_limit to: 5, within: 10.minutes, only: :test, by: -> { Current.user.id }, with: -> { redirect_back_or_to root_path, alert: I18n.t("flash.rate_limited") }

  def update
    setting = AiSetting.instance
    if setting.change(params.permit(:provider, :model_fast, :model_smart, *AiSetting::KEYS.values), by: Current.user)
      redirect_back_or_to root_path, notice: t("flash.ai_saved")
    else
      back_with_errors(setting)
    end
  end

  # Volta para as variáveis de ambiente (ou para nenhuma configuração).
  def destroy
    AiSetting.current&.destroy!
    redirect_back_or_to root_path, notice: t("flash.ai_removed")
  end

  # Apaga só a chave de um provedor; o resto da configuração fica.
  def remove_key
    provider = params[:provider].to_s
    return deny! unless AiSetting::KEYS.key?(provider)
    AiSetting.current&.remove_key!(provider, by: Current.user)
    redirect_back_or_to root_path, notice: t("flash.ai_key_removed")
  end

  def test
    if !Ai.available?
      redirect_back_or_to root_path, alert: t("flash.ai_test_unavailable")
    elsif (error = Ai.ping)
      redirect_back_or_to root_path, alert: t("flash.ai_test_failed", error:)
    else
      redirect_back_or_to root_path, notice: t("flash.ai_test_ok")
    end
  end
end
