# Grande frente da empresa (ex.: Crescimento, Produto). Agrupa objetivos.
class Pillar < ApplicationRecord
  include StrategyTracked
  TRACKED = %w[name].freeze

  has_many :objectives, -> { order(:position, :id) }, dependent: :nullify

  normalizes :name, with: ->(n) { n.squish }
  validates :name, presence: true, length: { maximum: 80 }, uniqueness: { case_sensitive: false }

  before_create { self.position = (Pillar.maximum(:position) || -1) + 1 }

  # Pelo id ou pelo nome; um nome novo cria o pilar (usado pela IA).
  def self.resolve(id: nil, name: nil)
    return find(id) if id.present?
    find_or_create_by!(name: name.squish) if name.present?
  end
end
