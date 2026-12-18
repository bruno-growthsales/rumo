class User < ApplicationRecord
  COLORS = %w[cinza azul dourado verde terracota preto].freeze
  LOCALES = %w[pt-BR en es].freeze

  has_secure_password
  # Link do convite (conta nova) vale 7 dias, não os 15 minutos do "esqueci a senha".
  # Muda com o sal da senha: depois que a pessoa define a senha, o link para de valer.
  generates_token_for :invitation, expires_in: 7.days do
    password_salt.last(10)
  end
  has_many :sessions, dependent: :destroy
  # Só o que a pessoa aceitou dá acesso; convites pendentes ficam à parte
  has_many :memberships, -> { accepted }, dependent: :destroy
  has_many :invitations, -> { pending }, class_name: "Membership", dependent: :destroy
  has_many :projects, through: :memberships
  has_many :assignments, dependent: :destroy
  has_many :notification_preferences, dependent: :destroy
  has_many :notification_reads, dependent: :delete_all
  has_many :comments, dependent: :destroy
  has_many :api_tokens, dependent: :delete_all
  has_many :time_entries, dependent: :delete_all
  has_one :avatar, dependent: :delete
  has_many :owned_objectives, class_name: "Objective", foreign_key: :owner_id, inverse_of: :owner, dependent: :nullify
  has_many :metric_readings, foreign_key: :author_id, inverse_of: :author, dependent: :nullify

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :name, with: ->(n) { n.squish }
  normalizes :avatar_initials, with: ->(i) { i.gsub(/\s+/, "").upcase.presence }

  validates :name, presence: true
  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :color, inclusion: { in: COLORS }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :locale, inclusion: { in: LOCALES }, allow_blank: true
  validates :avatar_initials, length: { maximum: 3 }, allow_nil: true

  def avatar_url = ("/avatars/#{id}?v=#{avatar_version}" if avatar_version)

  # Troca a foto; nil apaga. A versão nova invalida o cache do navegador.
  def replace_avatar!(file)
    transaction do
      if file
        (avatar || build_avatar).update!(content_type: file.content_type, data: file.read)
        update_column(:avatar_version, SecureRandom.hex(4))
      else
        avatar&.destroy!
        update_column(:avatar_version, nil)
      end
    end
  end

  # Iniciais escolhidas pela pessoa; sem elas, as tiradas do nome.
  def initials = avatar_initials.presence || auto_initials

  # "Ana Paula de Souza" -> "AP"; "Bruno" -> "BR"
  def auto_initials
    words = name.to_s.split(/\s+/).reject { |w| w.match?(/\A(de|da|do|das|dos|e|·)\z/i) }
    (words[1] ? words[0][0] + words[1][0] : words[0].to_s[0, 2]).upcase
  end

  # Trocar e-mail ou senha pede a senha atual: sessão aberta e esquecida não basta.
  def update_profile(attrs, current_password)
    assign_attributes(attrs)
    self.password_challenge = current_password.to_s if email_address_changed? || password_digest_changed?
    save
  end

  # Qualquer troca de senha (link do convite, "esqueci a senha", perfil) tira a marca de
  # senha gerada pelo convite: a partir daí a senha é da pessoa.
  before_update { self.invite_password = false if password_digest_changed? && !invite_password_changed? }

  # Conta que a pessoa já usa. Só a que ainda tem a senha gerada pelo convite (que ninguém
  # conhece), sem projeto aceito nem sessão, pode ganhar senha provisória.
  def activated? = !invite_password? || memberships.exists? || sessions.exists?

  # Senha provisória legível (sem 0/O, 1/l), para passar por mensagem. Derruba sessões abertas.
  # Depois dela a conta conta como ativada: outro convite não troca a senha de novo.
  def reset_temporary_password!
    password = Array.new(3) { SecureRandom.base58(4) }.join("-")
    update!(password:, invite_password: false)
    sessions.destroy_all
    password
  end

  def role_in(project)
    memberships.find_by(project: project)&.role
  end

  def preference(kind)
    pref = notification_preferences.find { |p| p.kind == kind.to_s }
    pref || NotificationPreference.new(kind: kind, bell: true, mail: kind.to_s == "prazo")
  end
end
