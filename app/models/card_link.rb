# Ligação entre dois cards. Em blocks, from_card é a predecessora e to_card a sucessora:
#   fs (padrão): a sucessora só começa quando a predecessora termina;
#   ss: só começa quando a predecessora começa;
#   ff: só termina quando a predecessora termina;
#   sf: só termina quando a predecessora começa.
# lag_days é a folga (ou antecipação, se negativa) em dias; vale só para as datas, não para a trava.
# relates e duplicates não travam nada.
#
# Os cards podem ser de projetos diferentes, desde que a pessoa acesse os dois e possa
# editar os dois (Card#link_to! e TaskApi conferem com Permission). Cada lado entra no
# histórico do próprio projeto.
class CardLink < ApplicationRecord
  KINDS = %w[blocks relates duplicates].freeze
  DEPENDENCIES = %w[fs ss ff sf].freeze
  # Começar depende destes tipos; terminar, dos outros.
  START_TYPES = %w[fs ss].freeze
  LAG_RANGE = -365..365

  belongs_to :from_card, class_name: "Card"
  belongs_to :to_card, class_name: "Card"
  belongs_to :creator, class_name: "User", optional: true

  inertia_broadcasts_to ->(link) { link.from_card&.project }
  after_commit { inertia_broadcast_later(to_card.project) if to_card && to_card.project_id != from_card&.project_id }

  enum :kind, KINDS.index_by(&:itself), validate: true

  before_validation { self.dependency = blocks? ? dependency.presence || "fs" : nil }
  before_validation { self.lag_days = blocks? ? lag_days.to_i : 0 }

  validates :dependency, inclusion: { in: DEPENDENCIES }, if: :blocks?
  validates :lag_days, numericality: { only_integer: true, in: LAG_RANGE }
  validate :not_self
  validate :not_repeated
  validate :without_cycle, if: :blocks?

  scope :blocking, -> { where(kind: "blocks") }

  def start? = START_TYPES.include?(dependency)

  # A predecessora ainda impede a sucessora? Cancelada não impede (não vai acontecer).
  def blocking?
    pred = from_card
    return false unless blocks? && pred && !pred.canceled?
    # fs/ff esperam o fim da predecessora; ss/sf, o início (Executando).
    %w[fs ff].include?(dependency) ? !pred.finished? : pred.stage_number < 2
  end

  # Código neutro do histórico, do ponto de vista de um dos cards: blocks:fs:2,
  # blocked_by:ss:0, relates, duplicates, duplicated_by. O cliente traduz.
  def code_for(card)
    out = card.id == from_card_id
    case kind
    when "blocks" then [ out ? "blocks" : "blocked_by", dependency, lag_days ].join(":")
    when "duplicates" then out ? "duplicates" : "duplicated_by"
    else "relates"
    end
  end

  def other(card) = card.id == from_card_id ? to_card : from_card

  # Remove a ligação com o registro no histórico dos dois cards.
  def remove!
    transaction do
      destroy!
      log!("link.removed")
    end
  end

  # O histórico de um projeto não guarda título de card de outro projeto:
  # quem lê esse histórico pode não ter acesso ao outro lado. Fica só "#id".
  def log!(what)
    [ from_card, to_card ].each { |c| c.log!(kind: "acao", what:, from: code_for(c), to: logged_name(c)) }
  end

  def logged_name(card)
    o = other(card)
    o.project_id == card.project_id ? o.title : "##{o.id}"
  end

  private
    def not_self
      errors.add(:to_card, :self) if from_card_id && from_card_id == to_card_id
    end

    # Uma ligação só entre dois cards, em qualquer sentido.
    def not_repeated
      return unless from_card_id && to_card_id
      pair = CardLink.where(from_card_id:, to_card_id:).or(CardLink.where(from_card_id: to_card_id, to_card_id: from_card_id))
      errors.add(:to_card, :taken) if pair.where.not(id:).exists?
    end

    # A nova sucessora não pode já chegar na predecessora (busca em largura nos bloqueios).
    def without_cycle
      return unless from_card_id && to_card_id
      seen = Set[to_card_id]
      level = [ to_card_id ]
      while level.any?
        return errors.add(:to_card, :cycle) if level.include?(from_card_id)
        level = CardLink.blocking.where(from_card_id: level).where.not(id:).pluck(:to_card_id).uniq - seen.to_a
        seen.merge(level)
      end
    end
end
