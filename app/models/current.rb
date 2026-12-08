class Current < ActiveSupport::CurrentAttributes
  attribute :session
  # Onde a mudança aconteceu (Quadro, Cartão, Abertura rápida...). Vai para o histórico.
  attribute :via
  delegate :user, to: :session, allow_nil: true
end
