# Todo dia de manhã: pede atualização de status nos cards em Executando parados há dias.
class StatusRequestJob < ApplicationJob
  queue_as :default

  def perform(now: Time.current) = StatusRequest.ask_stale!(now:)
end
