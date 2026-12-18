# Cronômetro opcional: liga num card (o que estiver aberto, em qualquer card, fecha) e para.
class TimersController < ApplicationController
  def create
    card = Card.where(project: Current.user.projects).find(params[:card_id])
    @current_project = card.project
    return deny! unless permission.can_track?(card)
    TimeEntry.start!(user: Current.user, card:, note: params[:note])
    redirect_back_or_to project_path(card.project, card: card.id), notice: t("flash.timer_started")
  end

  def destroy
    Current.user.time_entries.running.first&.stop!
    redirect_back_or_to root_path, notice: t("flash.timer_stopped")
  end
end
