class ApplicationMailer < ActionMailer::Base
  # Lidos na hora de cada envio (inclusive nos jobs do deliver_later): salvar o SMTP
  # na interface vale sem reiniciar.
  default from: -> { SmtpSetting.from }
  layout "mailer"

  after_action :use_interface_smtp

  private
    # O SMTP da interface vale mais que o das variáveis de ambiente. Só troca quando o
    # envio já é por SMTP: em teste (:test) nada sai de verdade.
    def use_interface_smtp
      setting = SmtpSetting.current
      mail.delivery_method.settings.merge!(setting.to_smtp) if setting && mail.delivery_method.is_a?(Mail::SMTP)
    end
end
