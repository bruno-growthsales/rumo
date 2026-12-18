# Passos do checklist do card (e, nas ações de um passo, também os de solução).
# As regras ficam em Card e Step, as mesmas usadas pelo TaskApi (MCP).
class StepsController < ApplicationController
  FIELDS = [ :title, :starts_on, :due_on, { assignee_ids: [] } ].freeze

  before_action :set_card, only: %i[create reorder]
  before_action :set_step, except: %i[create reorder]
  before_action :authorize!

  def create
    @card.add_step!(step_params)
    redirect_back_or_to project_path(@card.project)
  rescue ActiveRecord::RecordInvalid => e
    back_with_errors(e.record)
  end

  def update
    @step.update_logged!(step_params)
    redirect_back_or_to project_path(@card.project)
  rescue ActiveRecord::RecordInvalid
    back_with_errors(@step)
  end

  def toggle
    @step.toggle_logged!
    redirect_back_or_to project_path(@card.project)
  end

  def destroy
    @step.remove_logged!
    redirect_back_or_to project_path(@card.project)
  end

  # O passo vira subtarefa (card filho); o painel continua no card de antes.
  def to_subtask
    return deny! unless permission.can_create?
    @step.to_subtask!
    redirect_back_or_to project_path(@card.project, card: @card.id), notice: t("flash.step_to_subtask")
  rescue ActiveRecord::RecordInvalid => e
    back_with_errors(e.record)
  end

  def reorder
    @card.reorder_steps!(params[:ids])
    redirect_back_or_to project_path(@card.project)
  end

  private
    def set_card
      @card = Card.where(project: Current.user.projects).find(params[:card_id])
      @current_project = @card.project
    end

    # Passo do card ou de uma solução ativa, só nos projetos da pessoa.
    def set_step
      projects = Current.user.projects.select(:id)
      cards = Card.where(project_id: projects).select(:id)
      solutions = Solution.kept.where(card_id: cards).select(:id)
      @step = Step.where(card_id: cards).or(Step.where(solution_id: solutions)).find(params[:id])
      @card = @step.owner_card
      @current_project = @card.project
    end

    def authorize!
      deny! unless permission.can_edit?(@card)
    end

    def step_params = params.require(:step).permit(*FIELDS)
end
