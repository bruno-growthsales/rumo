# Endpoint MCP (Streamable HTTP, sem sessão): POST /mcp com "Authorization: Bearer <token>".
# O token é pessoal (Configurações › Perfil) e age com as permissões de quem o criou.
# Token marcado como agente (rotina agendada) grava a origem "ai" em vez de "mcp".
class McpController < ActionController::API
  include ActionController::HttpAuthentication::Token::ControllerMethods

  before_action :authenticate_token!
  rate_limit to: 300, within: 1.minute, by: -> { Current.api_token.id }, with: -> { head :too_many_requests }
  around_action :with_user_locale

  def create
    Current.via = Current.api_token.via("mcp")
    server = RumoMcp.server(Current.user, base_url: request.base_url)
    # Cada POST se basta (stateless) e responde JSON; render junta o corpo, então não há stream.
    # O Host já passa pelo config.hosts do Rails, e toda chamada exige o token (sem cookie):
    # por isso o transporte aceita o host da requisição e qualquer Origin.
    transport = MCP::Server::Transports::StreamableHTTPTransport.new(
      server, stateless: true, serve_subscriptions_listen: false, enable_json_response: true,
      allowed_hosts: [ request.host ], allowed_origins: :any
    )
    status, headers, body = transport.handle_request(request)
    headers.each { |k, v| response.headers[k] = v }
    render body: Array(body).join, status:, content_type: headers["Content-Type"] || "application/json"
  end

  private
    def authenticate_token!
      Current.api_token = authenticate_with_http_token { |plain, _| ApiToken.authenticate(plain) }
      return request_http_token_authentication("Rumo") unless Current.api_token
      Sentry.set_user(id: Current.user.id)
    end

    def with_user_locale(&) = I18n.with_locale(Current.user.locale.presence || I18n.default_locale, &)
end
