class CardsController < ApplicationController
  FIELDS = %i[title impact area_id exec_area_id owner_id kpi goal pivot measure_start measure_end impediments delivery evidence_data result_real hit learned].freeze

  before_action :set_card, except: %i[create reorder]

  def create
    project = Current.user.projects.find(params[:project_id])
    return deny! unless Permission.new(Current.user, project).can_create?

    card = project.cards.new(params.permit(:title, :impact, :area_id, :origin_card_id).merge(creator: Current.user, stage: :idea, position: project.cards.idea.count))
    Card.transaction do
      card.save!
      idea = params[:idea]
      if idea.present? && idea[:title].present?
        sol = card.solutions.create!(idea.permit(:title, :impact, :confidence, :ease, :evidence))
        card.log!(kind: "acao", what: "idea.created", to: sol.title, solution: sol)
      end
    end
    # "Todos os projetos" volta para lá; "Salvar e criar ideias" abre o modal rápido do card novo.
    todos = params[:back] == "todos"
    if params[:then] == "quick"
      flash.inertia[:quick] = card.id
      redirect_to todos ? all_projects_path : project_path(project), notice: t("flash.card_created")
    else
      redirect_to todos ? all_projects_path(card: card.id) : project_path(project, card: card.id), notice: t("flash.card_created")
    end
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
    if reached == target
      redirect_back_or_to project_path(@card.project), notice: t("flash.moved", stage: @card.stage_name)
    else
      # Recusa por requisito: o cliente abre o modal rápido do card mostrando o que falta.
      flash.inertia[:refused] = { cardId: @card.id, to: target } if @card.missing.any?
      redirect_back_or_to project_path(@card.project)
    end
  end

  def cancel
    return deny! unless permission.can_move?(@card)
    return redirect_back_or_to(project_path(@card.project)) if @card.canceled?
    @card.cancel!(params[:reason])
    # O aviso vem com "Desfazer" no cliente (como a mudança de etapa).
    flash.inertia[:canceled] = { cardId: @card.id, message: t("flash.card_canceled") }
    redirect_back_or_to project_path(@card.project)
  end

  # Com undo, volta para a etapa em que o card estava ao ser cancelado.
  def reopen
    return deny! unless permission.can_move?(@card)
    undo = params[:undo].present?
    @card.reopen!(to: undo ? @card.stage_before_cancel : 0)
    notice = undo ? t("flash.card_restored", stage: @card.stage_name) : t("flash.card_reopened")
    redirect_back_or_to project_path(@card.project), notice:
  end

  # Ordem manual dentro de uma coluna: recebe os ids na nova ordem.
  def reorder
    project = Current.user.projects.find(params[:project_id])
    return deny! unless Permission.new(Current.user, project).manager?
    ids = Array(params[:ids]).map(&:to_i)
    Card.transaction do
      project.cards.where(id: ids).find_each { |c| c.update_columns(position: ids.index(c.id), updated_at: Time.current) }
    end
    project.touch
    InertiaRails::LiveBroadcast.broadcast_later(project)
    redirect_back_or_to project_path(project)
  end

  private
    def set_card
      @card = Card.where(project: Current.user.projects).find(params[:id])
      @current_project = @card.project
    end
end
