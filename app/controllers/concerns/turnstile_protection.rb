# Recusa o envio sem o Turnstile resolvido. Vem depois do rate_limit, que
# continua contando as tentativas.
module TurnstileProtection
  extend ActiveSupport::Concern

  class_methods do
    def protect_with_turnstile(only:, back:)
      before_action(only:) do
        redirect_to send(back), alert: t("flash.turnstile_failed") unless Turnstile.valid?(params[Turnstile::FIELD])
      end
    end
  end
end
