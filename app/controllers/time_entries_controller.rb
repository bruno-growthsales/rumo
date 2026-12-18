# Horas lançadas à mão no card. Editar e apagar só quem lançou (Permission#can_edit_time?).
class TimeEntriesController < ApplicationController
  before_action :set_entry, only: %i[update destroy]

  def create
    card = Card.where(project: Current.user.projects).find(params[:card_id])
    @current_project = card.project
    return deny! unless permission.can_track?(card)
    entry = card.time_entries.new(entry_params.merge(user: Current.user, source: "manual", via: Current.via))
    entry.save ? redirect_back_or_to(project_path(card.project, card: card.id), notice: t("flash.time_saved")) : back_with_errors(entry)
  end

  def update
    return deny! unless permission.can_edit_time?(@entry)
    @entry.update(entry_params) ? redirect_back_or_to(project_path(@current_project, card: @entry.card_id), notice: t("flash.time_saved")) : back_with_errors(@entry)
  end

  def destroy
    return deny! unless permission.can_edit_time?(@entry)
    @entry.destroy!
    redirect_back_or_to project_path(@current_project, card: @entry.card_id), notice: t("flash.time_removed")
  end

  private
    def set_entry
      @entry = TimeEntry.joins(:card).where(cards: { project_id: Current.user.projects.select(:id) }).find(params[:id])
      @current_project = @entry.card.project
    end

    def entry_params = params.permit(:started_at, :ended_at, :note, :duration, :day)
end
