require "net/http"

# Cloudflare Turnstile: prova de que é uma pessoa no login, no cadastro e no
# "esqueci a senha". Só vale com TURNSTILE_SITE_KEY e TURNSTILE_SECRET_KEY;
# sem elas (desenvolvimento, testes, instalações sem Cloudflare) passa direto.
module Turnstile
  VERIFY_URL = URI("https://challenges.cloudflare.com/turnstile/v0/siteverify").freeze
  FIELD = "cf-turnstile-response".freeze

  # Quem confere o token. Os testes trocam por um falso para não chamar a Cloudflare.
  mattr_accessor :verifier, default: ->(token) { siteverify(token) }

  def self.site_key = ENV["TURNSTILE_SITE_KEY"].presence
  def self.secret_key = ENV["TURNSTILE_SECRET_KEY"].presence
  def self.enabled? = site_key.present? && secret_key.present?

  def self.valid?(token)
    return true unless enabled?
    token.present? && verifier.call(token)
  end

  # Falha fechada: se a Cloudflare não responder, o envio é recusado (a pessoa tenta de novo).
  def self.siteverify(token)
    body = URI.encode_www_form(secret: secret_key, response: token)
    response = Net::HTTP.start(VERIFY_URL.host, VERIFY_URL.port, use_ssl: true, open_timeout: 3, read_timeout: 5) do |http|
      http.post(VERIFY_URL.path, body, "Content-Type" => "application/x-www-form-urlencoded")
    end
    JSON.parse(response.body)["success"] == true
  rescue StandardError => e
    Rails.logger.warn("Turnstile indisponível: #{e.class}")
    false
  end
end
