# Token pessoal para clientes MCP (Claude, Cursor...). Age em nome da pessoa, com as
# mesmas permissões dela. Só o hash fica no banco; o token aparece uma vez, ao criar.
# Token de agente é o de uma rotina autônoma (sem pessoa conferindo cada passo): marcado na
# criação, não muda depois, e tudo o que ele faz entra no histórico com origem "ai".
class ApiToken < ApplicationRecord
  PREFIX = "rumo_".freeze
  # Uso gravado no máximo a cada 5 minutos, pra não escrever a cada chamada.
  TOUCH_EVERY = 5.minutes

  belongs_to :user

  normalizes :name, with: ->(n) { n.squish }
  validates :name, presence: true, length: { maximum: 60 }

  def self.digest(plain) = Digest::SHA256.hexdigest(plain.to_s)

  # Devolve o registro e o token em texto, que não fica guardado.
  def self.issue!(user, name, agent: false)
    plain = PREFIX + SecureRandom.base58(40)
    [ user.api_tokens.create!(name:, agent:, token_digest: digest(plain)), plain ]
  end

  def self.authenticate(plain)
    return if plain.blank? || !plain.start_with?(PREFIX)
    find_by(token_digest: digest(plain))&.tap(&:mark_used!)
  end

  def mark_used!
    update_column(:last_used_at, Time.current) if last_used_at.nil? || last_used_at < TOUCH_EVERY.ago
  end

  # Origem gravada no histórico: a do canal (mcp, api) ou "ai" quando é um agente.
  def via(channel) = agent? ? "ai" : channel

  def to_h = { id:, name:, agent:, createdAt: created_at.iso8601, lastUsedAt: last_used_at&.iso8601 }
end
