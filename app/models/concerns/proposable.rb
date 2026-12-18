# Item criado pela IA como proposta: fica marcado até alguém aceitar ou descartar.
# O lote (batch_id) junta o que foi criado de uma vez, para desfazer tudo junto.
module Proposable
  extend ActiveSupport::Concern

  included do
    scope :proposed, -> { where(proposed: true) }
    scope :accepted, -> { where(proposed: false) }
    normalizes :batch_id, with: ->(b) { b.strip.presence }
    validates :batch_id, length: { maximum: 64 }
  end

  def accept!
    update!(proposed: false) if proposed?
    self
  end

  # Descartar só vale para o que ainda é proposta.
  def discard!
    raise ActiveRecord::RecordNotDestroyed.new("only proposed items can be discarded", self) unless proposed?
    destroy!
  end
end
