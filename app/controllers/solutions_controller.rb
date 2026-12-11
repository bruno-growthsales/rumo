class SolutionsController < ApplicationController
  FIELDS = [ :title, :impact, :confidence, :ease, :evidence, :starts_on, :due_on, :ready_criteria, :fallback_plan, :in_use,
            { assignee_ids: [], steps_attributes: [ [ :id, :title, :done, :starts_on, :due_on, :position, :_destroy, { assignee_ids: [] } ] ] } ].freeze

  before_action :set_card, only: %i[create reorder]
  before_action :set_solution, except: %i[create reorder]
  before_action :authorize!

  def create
    @card.add_solution!(solution_params)
    redirect_back_or_to project_path(@card.project)
  rescue ActiveRecord::RecordInvalid => e
    back_with_errors(e.record)
  end

  def update
    @solution.update_logged!(solution_params)
    redirect_back_or_to project_path(@card.project)
  rescue ActiveRecord::RecordInvalid
    back_with_errors(@solution)
  end

  # Liga e desliga: em uso, concluída, travada.
  def toggle
    return head(:unprocessable_entity) unless Solution::TOGGLES.include?(params[:field])
    @solution.toggle_logged!(params[:field])
    redirect_back_or_to project_path(@card.project)
  end

  def toggle_step
    @solution.toggle_step_logged!(@solution.steps.find(params.require(:step_id)))
    redirect_back_or_to project_path(@card.project)
  end

  # Remove sem apagar: o cliente mostra o aviso com "Desfazer".
  def destroy
    @solution.discard!
    flash.inertia[:removed] = { solutionId: @solution.id, message: t("flash.#{@solution.noun}_removed") }
    redirect_back_or_to project_path(@card.project)
  end

  def restore
    @solution.restore!
    redirect_back_or_to project_path(@card.project), notice: t("flash.#{@solution.noun}_restored")
  end

  # Ordem manual das soluções do card.
  def reorder
    ids = Array(params[:ids]).map(&:to_i)
    Solution.transaction { @card.solutions.where(id: ids).find_each { |s| s.update_columns(position: ids.index(s.id)) } }
    @card.touch
    redirect_back_or_to project_path(@card.project)
  end

  private
    def set_card
      @card = Card.where(project: Current.user.projects).find(params[:card_id])
      @current_project = @card.project
    end

    # Removida só aceita restaurar; as outras ações só veem as ativas.
    def set_solution
      scope = action_name == "restore" ? Solution.discarded : Solution.kept
      @solution = scope.joins(:card).where(cards: { project_id: Current.user.projects.select(:id) }).find(params[:id])
      @card = @solution.card
      @current_project = @card.project
    end

    def authorize!
      deny! unless permission.can_edit?(@card)
    end

    def solution_params
      permitted = params.require(:solution).permit(*FIELDS)
      member_ids = @card.project.memberships.pluck(:user_id)
      permitted[:assignee_ids] = Array(permitted[:assignee_ids]).map(&:to_i) & member_ids if permitted.key?(:assignee_ids)
      Array(permitted[:steps_attributes]).each do |step|
        step[:assignee_ids] = Array(step[:assignee_ids]).map(&:to_i) & member_ids if step.key?(:assignee_ids)
      end
      permitted
    end
end
