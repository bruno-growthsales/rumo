# Vetor de significado de um card, gerado por CardEmbeddingJob quando muda o texto que conta
# (Card::EMBEDDED_FIELDS e os títulos das ideias). Só existe em projeto com IA ligada.
class CardEmbedding < ApplicationRecord
  belongs_to :card

  has_neighbors :embedding, dimensions: Ai::EMBEDDING_DIMENSIONS

  validates :model, :content_hash, presence: true

  # Recalcula se o texto ou o modelo mudou. Sem IA, sem chave ou sem texto, não faz nada.
  def self.refresh!(card)
    return unless card.embeddable?
    text = card.embedding_text
    return if text.blank?
    model = Ai.config.embed_model
    digest = Digest::SHA256.hexdigest("#{model}\n#{text}")
    record = find_or_initialize_by(card:)
    return record if record.persisted? && record.content_hash == digest

    record.update!(model:, content_hash: digest, embedding: Ai.embed(text, project: card.project))
    record
  end
end
