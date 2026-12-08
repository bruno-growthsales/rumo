# Comentário no card. Menções usam "@Nome" de quem é do projeto e viram notificação.
class Comment < ApplicationRecord
  belongs_to :card, touch: true
  belongs_to :user

  normalizes :body, with: ->(b) { b.strip }
  validates :body, presence: true, length: { maximum: 5000 }

  before_save :extract_mentions

  def mentioned?(u) = mentioned_user_ids.include?(u.id)

  private
    # Nomes mais longos primeiro, para "@Ana Paula" não virar "@Ana".
    def extract_mentions
      text = body.downcase
      members = card.project.users.reject { |u| u.id == user_id }.sort_by { |u| -u.name.size }
      self.mentioned_user_ids = members.select { |u| text.include?("@#{u.name.downcase}") }.map(&:id)
    end
end
