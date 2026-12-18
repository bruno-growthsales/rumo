# Leitura de métrica por integração (planilha, CRM, webhook): POST /api/metrics/:metric_id/readings
# com "Authorization: Bearer <token pessoal>" e JSON { "value": 410, "date": "2026-12-18" }.
# O token é o mesmo do MCP e age com as permissões de quem o criou.
module Api
  class MetricReadingsController < ActionController::API
    include ActionController::HttpAuthentication::Token::ControllerMethods

    before_action :authenticate_token!
    rate_limit to: 120, within: 1.minute, by: -> { Current.api_token.id }, with: -> { head :too_many_requests }
    around_action { |_, action| I18n.with_locale(Current.user.locale.presence || I18n.default_locale, &action) }

    def create
      Current.via = Current.api_token.via("api")
      api = StrategyApi.new(Current.user, base_url: request.base_url)
      render json: api.record_metric(metric_id: params[:metric_id], value: params.require(:value), date: params[:date]), status: :created
    rescue StrategyApi::Denied => e
      render json: { error: e.message }, status: :forbidden
    rescue StrategyApi::NotFound => e
      render json: { error: e.message }, status: :not_found
    rescue StrategyApi::Error => e
      render json: { error: e.message }, status: :unprocessable_content
    rescue ActiveRecord::RecordInvalid => e
      render json: { error: e.record.errors.full_messages.to_sentence }, status: :unprocessable_content
    rescue ActionController::ParameterMissing => e
      render json: { error: e.message }, status: :unprocessable_content
    end

    private
      def authenticate_token!
        Current.api_token = authenticate_with_http_token { |plain, _| ApiToken.authenticate(plain) }
        request_http_token_authentication("Rumo") unless Current.api_token
      end
  end
end
