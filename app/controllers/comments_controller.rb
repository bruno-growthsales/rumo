class CommentsController < ApplicationController
  def create
    card = Card.where(project: Current.user.projects).find(params[:card_id])
    @current_project = card.project
    return deny! unless permission.member? && !permission.viewer?
    comment = card.comments.new(body: params[:body], user: Current.user)
    comment.save ? redirect_back_or_to(project_path(card.project, card: card.id)) : back_with_errors(comment)
  end

  # Só quem escreveu apaga o próprio comentário.
  def destroy
    comment = Current.user.comments.find(params[:id])
    comment.destroy!
    redirect_back_or_to project_path(comment.card.project, card: comment.card_id)
  end
end
