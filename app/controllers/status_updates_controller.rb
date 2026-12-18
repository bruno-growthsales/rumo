# Atualização de status do card: quem pode editar o card posta saúde e nota.
class StatusUpdatesController < ApplicationController
  def create
    card = Card.where(project: Current.user.projects).find(params[:card_id])
    @current_project = card.project
    return deny! unless permission.can_edit?(card)
    StatusUpdate.post!(card:, user: Current.user, health: params[:health], note: params[:note])
    redirect_back_or_to project_path(card.project, card: card.id)
  rescue ActiveRecord::RecordInvalid => e
    back_with_errors(e.record)
  end
end
