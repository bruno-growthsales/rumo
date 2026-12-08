class Project < ApplicationRecord
  ICE_MODES = %w[media produto].freeze

  # Áreas iniciais sugeridas por tipo de projeto.
  TEMPLATES = {
    "Empresa" => %w[Comercial Marketing Financeiro Operações Atendimento RH Administrativo],
    "Produto digital" => %w[Produto Design Desenvolvimento Marketing Vendas Suporte],
    "Evento" => %w[Programação Produção Comunicação Comercial Atendimento],
    "Campanha" => %w[Estratégia Criação Mídia Comercial],
    "Em branco" => %w[Geral]
  }.freeze

  has_many :memberships, dependent: :destroy
  has_many :users, through: :memberships
  has_many :areas, -> { order(:position, :name) }, dependent: :destroy
  has_many :cards, dependent: :destroy
  has_many :activity_logs, -> { order(:seq) }, dependent: :delete_all

  validates :name, presence: true
  validates :ice_mode, inclusion: { in: ICE_MODES }

  def self.create_from_template!(name:, template:, admin:)
    transaction do
      project = create!(name: name)
      Array(TEMPLATES[template] || TEMPLATES["Em branco"]).each_with_index do |area, i|
        project.areas.create!(name: area, position: i)
      end
      project.memberships.create!(user: admin, role: "admin")
      project
    end
  end

  # Confere a cadeia de hashes do histórico inteiro.
  def activity_intact?
    prev = ""
    activity_logs.each_with_index.all? do |log, i|
      ok = log.seq == i + 1 && log.digest == log.compute_digest(prev)
      prev = log.digest
      ok
    end
  end
end
