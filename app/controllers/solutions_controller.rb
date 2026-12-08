class SolutionsController < ApplicationController
  FIELDS = [ :title, :impact, :confidence, :ease, :evidence, :starts_on, :due_on, :ready_criteria, :fallback_plan, :in_use,
            { assignee_ids: [], steps_attributes: [ [ :id, :title, :done, :starts_on, :due_on, :position, :_destroy, { assignee_ids: [] } ] ] } ].freeze

  TOGGLES = {
    "in_use" => [ "Escolhida pra usar", "Saiu de uso" ],
    "done" => [ "Solução concluída", "Solução reaberta" ],
    "blocked" => [ "Solução travada", "Solução destravada" ]
  }.freeze

  before_action :set_card, only: :create
  before_action :set_solution, except: :create
  before_action :authorize!

  def create
    solution = @card.solutions.new(solution_params.merge(position: @card.solutions.size))
    Solution.transaction do
      solution.save!
      noun = @card.idea? ? "Ideia criada" : "Solução criada"
      summary = [ solution.title, Ice.text(solution.ice, @card.ice_mode), solution.assignee_names, Fmt.date(solution.effective_due) ].compact_blank.join(", ")
      @card.log!(kind: "acao", what: noun, to: summary, solution:)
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
      after = snapshot(@solution)
      after.each { |label, value| log(label, before[label], value) if before[label] != value }
      @solution.sync_done_from_steps!
    end
    redirect_back_or_to project_path(@card.project)
  rescue ActiveRecord::RecordInvalid
    back_with_errors(@solution)
  end

  # Liga e desliga: em uso, concluída, travada.
  def toggle
    field = TOGGLES.keys.find { |k| k == params[:field] }
    return head(:unprocessable_entity) unless field

    value = !@solution[field]
    Solution.transaction do
      @solution.update!(field => value)
      log(TOGGLES[field][value ? 0 : 1], nil, @solution.title)
    end
    redirect_back_or_to project_path(@card.project)
  end

  def toggle_step
    step = @solution.steps.find(params.require(:step_id))
    Solution.transaction do
      step.update!(done: !step.done)
      log(step.done ? "Passo concluído" : "Passo reaberto", nil, step.title)
      @solution.reload.sync_done_from_steps!
    end
    redirect_back_or_to project_path(@card.project)
  end

  def destroy
    noun = @card.idea? ? "Ideia removida" : "Solução removida"
    Solution.transaction do
      log(noun, nil, @solution.title)
      @solution.destroy!
    end
    redirect_back_or_to project_path(@card.project), notice: noun
  end

  private
    def set_card
      @card = Card.where(project: Current.user.projects).find(params[:card_id])
      @current_project = @card.project
    end

    def set_solution
      @solution = Solution.joins(:card).where(cards: { project_id: Current.user.projects.select(:id) }).find(params[:id])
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
      @card.log!(kind: "acao", what:, from:, to: to.presence || "vazio", solution: @solution)
    end

    # O que aparece no histórico quando a solução muda.
    def snapshot(s)
      steps = s.steps.map { |st| [ st.title, st.assignee_names, Fmt.range(st.starts_on, st.due_on) ].compact_blank.join(" ") }.join("; ")
      {
        "Nome" => s.title, "Notas ICE" => Ice.text(s.ice, @card.ice_mode), "Evidência" => s.evidence.to_s,
        "Responsável" => s.assignee_names, "Início" => Fmt.date(s.starts_on), "Prazo" => Fmt.date(s.due_on),
        "Pronto quando" => s.ready_criteria.to_s, "Se travar" => s.fallback_plan.to_s, "Passos" => steps,
        "Uso" => s.in_use ? "em uso" : "na fila"
      }
    end
end
