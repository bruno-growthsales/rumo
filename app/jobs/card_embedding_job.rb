# Gera ou atualiza o vetor de significado do card (CardEmbedding.refresh!). Sem IA, sem
# chave ou no limite do mês, não faz nada: o próximo texto alterado tenta de novo.
class CardEmbeddingJob < ApplicationJob
  queue_as :default

  retry_on Ai::Failed, wait: :polynomially_longer, attempts: 3
  discard_on ActiveJob::DeserializationError, Ai::Unavailable, Ai::OverBudget

  def perform(card) = CardEmbedding.refresh!(card)
end
