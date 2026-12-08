class ProjectsController < ApplicationController
  VIEWS = %w[quadro decidir fazer medir bi].freeze

  def show
    view = VIEWS.include?(params[:view]) ? params[:view] : "quadro"
    project = current_project
    render inertia: "projects/show", props: {
      view:,
      permission: permission.to_h,
      project: InertiaRails.live(project) { ProjectSnapshot.new(project, Current.user).to_h },
      openCardId: params[:card]&.to_i,
      history: -> { card_history(project, params[:card]) },
      criteria: Ice::CRITERIA,
      stageNames: Card::STAGE_NAMES,
      stageColors: Card::STAGE_COLORS,
      today: Date.current.iso8601
    }
  end

  def new
    render inertia: "projects/new", props: { templates: Project::TEMPLATES.keys }
  end

  def create
    project = Project.create_from_template!(name: params.require(:name), template: params[:template], admin: Current.user)
    redirect_to project_path(project), notice: "Projeto criado"
  rescue ActiveRecord::RecordInvalid, ActionController::ParameterMissing
    redirect_to new_project_path, inertia: { errors: { name: "Dê um nome ao projeto" } }
  end

  def update
    return deny! unless permission.can_admin?
    current_project.update(params.permit(:name, :ice_mode)) ? redirect_back_or_to(project_path(current_project)) : back_with_errors(current_project)
  end

  def destroy
    return deny! unless permission.can_admin?
    current_project.destroy!
    redirect_to root_path, notice: "Projeto removido"
  end

  private
    def card_history(project, card_id)
      return [] if card_id.blank?
      project.activity_logs.where(card_id: card_id).map do |l|
        { seq: l.seq, at: l.created_at.iso8601, by: l.actor_name, kind: l.kind, what: l.what, from: l.from_value, to: l.to_value, via: l.via, solutionId: l.solution_id, stage: l.stage }
      end
    end
end
