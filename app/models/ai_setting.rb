# IA da instância configurada pela interface por quem é admin do sistema. Uma linha só (id = 1).
# Cada campo preenchido aqui vale mais que a variável de ambiente correspondente; o que
# ficar vazio cai no ambiente (ver Ai::Config.effective).
#
# As chaves são só de escrita: ficam criptografadas na coluna e nunca voltam para a tela.
class AiSetting < ApplicationRecord
  # Coluna da chave e variável de ambiente de cada provedor.
  KEYS = { "anthropic" => :anthropic_api_key, "openrouter" => :openrouter_api_key }.freeze
  ENV_KEYS = { "anthropic" => "ANTHROPIC_API_KEY", "openrouter" => "OPENROUTER_API_KEY" }.freeze

  belongs_to :updated_by, class_name: "User", optional: true
  encrypts :anthropic_api_key, :openrouter_api_key

  normalizes :provider, with: ->(v) { v.strip.downcase.presence }
  normalizes :model_fast, :model_smart, :anthropic_api_key, :openrouter_api_key, with: ->(v) { v.strip.presence }

  validates :provider, inclusion: { in: Ai::PROVIDERS }
  validates :model_fast, :model_smart, length: { maximum: 200 }
  validates :anthropic_api_key, :openrouter_api_key, length: { maximum: 1_000 }

  def self.current = find_by(id: 1)
  def self.instance = current || new(id: 1)

  # De onde vem a configuração em uso: interface, variáveis de ambiente ou nenhuma.
  def self.source(env = ENV) = current ? "interface" : (Ai::Config.from_env(env).available? ? "env" : "none")

  # Origem da chave de cada provedor, sem a chave.
  def self.key_sources(env = ENV)
    setting = current
    Ai::PROVIDERS.index_with { |p| setting&.key_for(p).present? ? "interface" : (env[ENV_KEYS[p]].present? ? "env" : "none") }
  end

  # Chave em branco mantém a guardada. Apagar é com remove_key!.
  def change(attrs, by:)
    attrs = attrs.to_h.symbolize_keys
    KEYS.each_value { |column| attrs.delete(column) if attrs[column].blank? }
    update(attrs.merge(updated_by: by))
  end

  def remove_key!(provider, by:) = update!(KEYS.fetch(provider) => nil, updated_by: by)
  # Chave que não decifra (SECRET_KEY_BASE trocado) conta como ausente: a IA desliga em vez
  # de derrubar as telas, e a tela pede a chave de novo.
  def key_for(provider)
    KEYS[provider] && self[KEYS[provider]]
  rescue ActiveRecord::Encryption::Errors::Decryption
    nil
  end

  # O que a tela recebe. As chaves nunca saem daqui: só se existem ou não.
  def to_h
    { provider:, modelFast: model_fast, modelSmart: model_smart, keysSet: Ai::PROVIDERS.index_with { |p| key_for(p).present? },
      updatedAt: updated_at&.iso8601, updatedBy: updated_by&.name }
  end
end
