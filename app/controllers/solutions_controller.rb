class SolutionsController < ApplicationController
  FIELDS = [ :title, :impact, :confidence, :ease, :evidence, :starts_on, :due_on, :ready_criteria, :fallback_plan, :in_use,
            { assignee_ids: [], steps_attributes: [ [ :id, :title, :done, :starts_on, :due_on, :position, :_destroy, { assignee_ids: [] } ] ] } ].freeze
  TOGGLES = %w[in_use done blocked].freeze

  before_action :set_card, only: %i[create reorder]
  before_action :set_solution, except: %i[create reorder]
  before_action :authorize!

  def create
    solution = @card.solutions.new(solution_params.merge(position: @card.solutions.size))
    Solution.transaction do
      solution.save!
      @card.log!(kind: "acao", what: @card.idea? ? "idea.created" : "solution.created", to: solution.title, solution:)
      solution.sync_done_from_steps!
    end
    redirect_back_or_to project_path(@card.project)
  rescue ActiveRecord::RecordInvalid
    back_with_errors(solution)
  end

  def update
    before = snapshot(@solution)
    Solution.transaction do
      @solution.update!(solution_params)
      @solution.reload
      snapshot(@solution).each { |key, value| log("solution.#{key}", before[key], value) if before[key] != value }
      @solution.sync_done_from_steps!
    end
    redirect_back_or_to project_path(@card.project)
  rescue ActiveRecord::RecordInvalid
    back_with_errors(@solution)
  end

  # Liga e desliga: em uso, concluída, travada.
  def toggle
    field = TOGGLES.find { |k| k == params[:field] }
    return head(:unprocessable_entity) unless field

    value = !@solution[field]
    Solution.transaction do
      @solution.update!(field => value)
      log("solution.#{field}.#{value ? 'on' : 'off'}", nil, @solution.title)
    end
    redirect_back_or_to project_path(@card.project)
  end

  def toggle_step
    step = @solution.steps.find(params.require(:step_id))
    Solution.transaction do
      step.update!(done: !step.done)
      log("step.done.#{step.done ? 'on' : 'off'}", nil, step.title)
      @solution.reload.sync_done_from_steps!
    end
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

    def log(what, from, to)
      @card.log!(kind: "acao", what:, from:, to:, solution: @solution)
    end

    # Valores neutros que vão para o histórico quando a solução muda.
    def snapshot(s)
      steps = s.steps.map { |st| [ st.title, st.assignee_names, [ st.starts_on, st.due_on ].compact.map(&:iso8601).join("/") ].compact_blank.join(" ") }.join("; ")
      {
        "title" => s.title, "ice" => Ice.raw(s.ice), "evidence" => s.evidence.to_s,
        "assignees" => s.assignee_names, "starts_on" => s.starts_on&.iso8601.to_s, "due_on" => s.due_on&.iso8601.to_s,
        "ready_criteria" => s.ready_criteria.to_s, "fallback_plan" => s.fallback_plan.to_s, "steps" => steps,
        "usage" => s.in_use ? "in_use" : "queued"
      }
    end
end
