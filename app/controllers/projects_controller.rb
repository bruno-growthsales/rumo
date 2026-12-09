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
      # Projetos onde dá pra criar problema, com as áreas de cada um (seletor do Novo problema).
      createIn: -> { creatable_projects },
      today: Date.current.iso8601,
      # Opções do editor de colunas e cores (botão ao lado de Kanban/Lista)
      boardOptions: { stageColors: Project::STAGE_COLORS, listColumns: Project::LIST_COLUMNS }
    }
  end

  def new
    render inertia: "projects/new", props: { templates: Project::TEMPLATES }
  end

  def create
    project = Project.create_from_template!(name: params.require(:name), template: params[:template], admin: Current.user)
    redirect_to project_path(project), notice: t("flash.project_created")
  rescue ActiveRecord::RecordInvalid, ActionController::ParameterMissing
    redirect_to new_project_path, inertia: { errors: { name: t("errors.project_name") } }
  end

  def update
    return deny! unless permission.can_admin?
    attrs = params.permit(:name, :ice_mode).to_h
    if params[:board].present?
      board = params.require(:board).permit(list_columns: [], stages: [ %i[name color] ], column_names: Project::LIST_COLUMNS).to_h
      # Formulário comum manda as etapas como hash indexado ("0" => {...}).
      board[:stages] = board[:stages].values if board[:stages].is_a?(Hash)
      attrs[:board] = current_project.board.merge(board)
    end
    current_project.update(attrs) ? redirect_back_or_to(project_path(current_project), notice: t("flash.saved")) : back_with_errors(current_project)
  end

  def destroy
    return deny! unless permission.can_admin?
    current_project.destroy!
    redirect_to root_path, notice: t("flash.project_removed")
  end

  private
    def creatable_projects
      Permission.creatable_projects(Current.user).includes(:areas).order(:name).map do |p|
        { id: p.id, name: p.name, areas: p.areas.map { |a| { id: a.id, name: a.name } } }
      end
    end

    # Histórico e comentários do card aberto.
    def card_history(project, card_id)
      return { logs: [], comments: [] } if card_id.blank?
      card = project.cards.find_by(id: card_id)
      return { logs: [], comments: [] } unless card
      {
        logs: card.activity_logs.order(:seq).map { |l| ActivityLogPresenter.call(l) },
        comments: card.comments.includes(:user).map { |c| { id: c.id, body: c.body, at: c.created_at.iso8601, userId: c.user_id, userName: c.user.name, mine: c.user_id == Current.user.id } }
      }
    end
end
