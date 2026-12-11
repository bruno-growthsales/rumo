class Current < ActiveSupport::CurrentAttributes
  attribute :session
  # Onde a mudança aconteceu (Quadro, Cartão, Abertura rápida...). Vai para o histórico.
  attribute :via
  # Chamada do MCP: não há sessão de navegador, só o token da pessoa.
  attribute :api_token

  def user = session&.user || api_token&.user
end
