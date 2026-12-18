# Ligações entre cards (bloqueio, relacionado, duplicado). Os dois cards precisam estar
# nos projetos da pessoa e ela precisa poder editar os dois.
class CardLinksController < ApplicationController
  def create
    card = find_card(params[:card_id])
    other = find_card(params.require(:other_id))
    return deny! unless editable?(card) && editable?(other)
    card.link_to!(other, kind: params.require(:kind), dependency: params[:dependency], lag_days: params[:lag_days])
    redirect_back_or_to project_path(card.project, card: card.id)
  rescue ActiveRecord::RecordInvalid => e
    back_with_errors(e.record)
  end

  def destroy
    link = CardLink.where(from_card: visible_cards).where(to_card: visible_cards).find(params[:id])
    return deny! unless editable?(link.from_card) && editable?(link.to_card)
    link.remove!
    redirect_back_or_to project_path(link.from_card.project)
  end

  private
    def visible_cards = Card.where(project: Current.user.projects)
    def find_card(id) = visible_cards.find(id)
    def editable?(card) = Permission.new(Current.user, card.project).can_edit?(card)
end
