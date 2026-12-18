# Telas e ações das metas da empresa. A regra fica em StrategyApi (a mesma do MCP);
# aqui só a resposta Inertia: erro de validação volta pro formulário, falta de permissão vira aviso.
module StrategyAccess
  extend ActiveSupport::Concern

  included do
    # O último declarado vence: Denied (que também é Error) vem depois.
    rescue_from StrategyApi::Error, with: -> { redirect_to objectives_path, alert: t("flash.not_found") }
    rescue_from StrategyApi::Denied, with: -> { deny! }
    rescue_from ActiveRecord::RecordInvalid, with: ->(e) { back_with_errors(e.record) }
    rescue_from ActiveRecord::RecordNotDestroyed, with: ->(e) { redirect_back_or_to objectives_path, alert: e.record.errors.full_messages.to_sentence }
  end

  private
    def strategy = @strategy ||= StrategyApi.new(Current.user, base_url: request.base_url)

    # Chaves em camelCase para o cliente, como no resto das telas.
    def camel(data) = data.deep_transform_keys { it.to_s.camelize(:lower) }

    def done(notice = t("flash.saved")) = redirect_back_or_to(objectives_path, notice:)

    # Formulário comum manda tudo como texto: vazio vira nil.
    def fields(key, allowed) = params.require(key).permit(*allowed).to_h.symbolize_keys.transform_values(&:presence)
end
