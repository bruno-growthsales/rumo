require "net/smtp"

# Servidor de e-mail da instância, configurado pela interface por quem é admin do sistema.
# Uma linha só (id = 1). Quando existe, vale mais que as variáveis SMTP_*; sem ela,
# o envio segue o config/environments/production.rb.
class SmtpSetting < ApplicationRecord
  AUTHENTICATIONS = %w[plain login cram_md5].freeze
  DEFAULT_FROM = "Rumo <no-reply@rumo.localhost>".freeze
  # Rede presa não pode segurar o job nem a tela do e-mail de teste por minutos.
  TIMEOUT = 15
  # Falhas de rede, TLS e do servidor SMTP que o e-mail de teste mostra na tela.
  DELIVERY_ERRORS = [ Net::SMTPError, Timeout::Error, SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError, ArgumentError ].freeze

  belongs_to :updated_by, class_name: "User", optional: true
  encrypts :password

  normalizes :address, :username, :from_address, with: ->(v) { v.strip.presence }

  validates :address, presence: true
  validates :port, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 65_535 }
  validates :authentication, inclusion: { in: AUTHENTICATIONS }
  validate :from_address_format

  def self.current = find_by(id: 1)
  def self.instance = current || new(id: 1)

  # De onde vem a configuração em uso: interface, variáveis de ambiente ou nenhuma.
  def self.source = current ? "interface" : (ENV["SMTP_ADDRESS"].present? ? "env" : "none")
  def self.from = current&.from_address || ENV["MAIL_FROM"].presence || DEFAULT_FROM
  # Há por onde mandar: SMTP salvo ou nas variáveis. Fora do SMTP (dev, teste), o método do ambiente.
  def self.deliverable? = ActionMailer::Base.delivery_method != :smtp || source != "none"

  # Manda o e-mail de teste agora, sem fila. Devolve nil se saiu, ou o erro (sem a senha).
  def self.deliver_test(user)
    SystemMailer.smtp_test(user).deliver_now
    nil
  rescue *DELIVERY_ERRORS => e
    # Filtra a senha antes de cortar: cortar antes podia deixar o começo da senha visível.
    [ current&.password, ENV["SMTP_PASSWORD"] ].compact_blank.reduce("#{e.class}: #{e.message}") { |msg, pw| msg.gsub(pw, "[FILTERED]") }.truncate(300)
  end

  # Senha em branco mantém a guardada; remove_password apaga de propósito.
  def change(attrs, by:)
    attrs = attrs.to_h.symbolize_keys
    remove = ActiveModel::Type::Boolean.new.cast(attrs.delete(:remove_password))
    attrs.delete(:password) if attrs[:password].blank?
    attrs[:password] = nil if remove
    update(attrs.merge(updated_by: by))
  end

  # Opções do Mail::SMTP. Sem usuário não há autenticação; porta 465 é TLS direto (SMTPS).
  def to_smtp
    implicit_tls = port == 465
    { address:, port:, user_name: username, password: password.presence,
      authentication: username ? authentication.to_sym : nil,
      enable_starttls_auto: enable_starttls && !implicit_tls, tls: implicit_tls,
      open_timeout: TIMEOUT, read_timeout: TIMEOUT }
  end

  # O que a tela recebe. A senha nunca sai daqui: só se existe ou não.
  def to_h
    { address:, port:, username:, authentication:, enableStarttls: enable_starttls, fromAddress: from_address,
      passwordSet: password.present?, updatedAt: updated_at&.iso8601, updatedBy: updated_by&.name }
  end

  private
    def from_address_format
      return if from_address.blank?
      email = Mail::Address.new(from_address).address
      errors.add(:from_address, :invalid) unless email&.match?(URI::MailTo::EMAIL_REGEXP)
    rescue Mail::Field::ParseError
      errors.add(:from_address, :invalid)
    end
end
