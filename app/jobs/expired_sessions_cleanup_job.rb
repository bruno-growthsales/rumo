# Todo dia: apaga as sessões sem uso há mais de 30 dias.
class ExpiredSessionsCleanupJob < ApplicationJob
  queue_as :default

  def perform = Session.expired.in_batches.delete_all
end
