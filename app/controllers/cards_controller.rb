class CardsController < ApplicationController
  FIELDS = %i[title impact area_id exec_area_id owner_id kpi goal pivot measure_start measure_end impediments delivery evidence_data result_real hit learned].freeze

  before_action :set_card, except: :create

  def create
    project = Current.user.projects.find(params[:project_id])
    return deny! unless Permission.new(Current.user, project).can_create?

    card = project.cards.new(params.permit(:title, :impact, :area_id, :origin_card_id).merge(creator: Current.user, stage: :idea))
    Card.transaction do
      card.save!
      idea = params[:idea]
      if idea.present? && idea[:title].present?
        sol = card.solutions.create!(idea.permit(:title, :impact, :confidence, :ease, :evidence))
        card.log!(kind: "acao", what: "Ideia criada", to: [ sol.title, Ice.text(sol.ice, project.ice_mode) ].compact_blank.join(", "), solution: sol)
      end
    end
    redirect_to project_path(project, card: card.id), notice: "Problema criado"
  rescue ActiveRecord::RecordInvalid
    back_with_errors(card)
  end

  def update
    return deny! unless permission.can_edit?(@card)
    @card.update(params.permit(*FIELDS)) ? redirect_back_or_to(project_path(@card.project)) : back_with_errors(@card)
  end

  def move
    return deny! unless permission.can_move?(@card)
    before = @card.stage_number
    target = params.require(:stage).to_i
    reached = @card.move_to!(target)
    flash.inertia[:moved] = { cardId: @card.id, from: before, to: reached } if reached != before
    if reached == before
      redirect_back_or_to project_path(@card.project), alert: "Falta: #{@card.missing.join(', ')}"
    elsif reached < target
      redirect_back_or_to project_path(@card.project), alert: "Parou em #{@card.stage_name}. Falta: #{@card.missing.join(', ')}"
    else
      redirect_back_or_to project_path(@card.project), notice: "Movido pra #{@card.stage_name}"
    end
  end

  def cancel
    return deny! unless permission.can_move?(@card)
    @card.cancel!(params[:reason])
    redirect_back_or_to project_path(@card.project), notice: "Card cancelado"
  end

  def reopen
    return deny! unless permission.can_move?(@card)
    @card.reopen!
    redirect_back_or_to project_path(@card.project), notice: "Card reaberto como Ideia"
  end

  private
    def set_card
      @card = Card.where(project: Current.user.projects).find(params[:id])
      @current_project = @card.project
    end
end
