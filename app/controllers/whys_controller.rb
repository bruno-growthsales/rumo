# 5 Porquês do card. As regras ficam no modelo (Card#add_why!, Why#change!, #remove!,
# #mark_root!), as mesmas do MCP (add_why, update_why, remove_why, set_root_cause).
class WhysController < ApplicationController
  before_action :set_card, only: :create
  before_action :set_why, except: :create
  before_action :authorize!

  def create
    @card.add_why!(params.require(:body))
    redirect_back_or_to project_path(@card.project)
  rescue ActiveRecord::RecordInvalid => e
    back_with_errors(e.record)
  end

  def update
    @why.change!(params.require(:body))
    redirect_back_or_to project_path(@card.project)
  rescue ActiveRecord::RecordInvalid => e
    back_with_errors(e.record)
  end

  def destroy
    @why.remove!
    redirect_back_or_to project_path(@card.project)
  end

  # Marca (root=true) ou desmarca a causa raiz.
  def root
    @why.mark_root!(ActiveModel::Type::Boolean.new.cast(params.fetch(:root, true)))
    redirect_back_or_to project_path(@card.project)
  end

  private
    def set_card
      @card = Card.where(project: Current.user.projects).find(params[:card_id])
      @current_project = @card.project
    end

    def set_why
      @why = Why.joins(:card).where(cards: { project_id: Current.user.projects.select(:id) }).find(params[:id])
      @card = @why.card
      @current_project = @card.project
    end

    # Quem edita o card edita os porquês; no fluxo de tarefas a seção não existe.
    def authorize!
      deny! unless permission.can_edit?(@card) && !@card.project.tasks?
    end
end
