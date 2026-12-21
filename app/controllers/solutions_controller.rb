# Ideias do card. "Usar" cria a subtarefa (Solution#use!), a mesma regra do MCP (use_idea).
class SolutionsController < ApplicationController
  FIELDS = [ :title, :impact, :confidence, :ease, :reach, :effort, :urgency, :risk_reduction, :moscow, :evidence, :starts_on, :due_on, :ready_criteria, :fallback_plan, { assignee_ids: [] } ].freeze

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

  # A ideia vira subtarefa do card e sai da lista de ideias.
  def use
    return deny! unless permission.can_create?
    @solution.use!
    redirect_back_or_to project_path(@card.project), notice: t("flash.idea_used")
  rescue ActiveRecord::RecordInvalid => e
    back_with_errors(e.record)
  end

  # Remove sem apagar: o cliente mostra o aviso com "Desfazer".
  def destroy
    @solution.discard!
    flash.inertia[:removed] = { solutionId: @solution.id, message: t("flash.idea_removed") }
    redirect_back_or_to project_path(@card.project)
  rescue ActiveRecord::RecordInvalid
    back_with_errors(@solution)
  end

  def restore
    @solution.restore!
    redirect_back_or_to project_path(@card.project), notice: t("flash.idea_restored")
  end

  # Ordem manual das ideias do card.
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
      permitted[:assignee_ids] = @card.member_ids_in(permitted[:assignee_ids]) if permitted.key?(:assignee_ids)
      permitted
    end
end
