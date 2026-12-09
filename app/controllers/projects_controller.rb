class ProjectsController < ApplicationController
  VIEWS = %w[quadro decidir fazer medir bi].freeze

  def show
    project = current_project
    render inertia: "projects/show", props: {
      view: chosen_view,
      permission: permission.to_h,
      project: InertiaRails.live(project) { ProjectSnapshot.new(project, Current.user).to_h },
      openCardId: params[:card]&.to_i,
      history: -> { card_history(project.cards, params[:card]) },
      today: Date.current.iso8601
    }
  end

  # "Todos os projetos" (/projects/todos): a mesma página do projeto, com um projeto virtual
  # que junta só os projetos em que a pessoa é membro aceito (Current.user.projects).
  # Escuta o canal de cada um deles, então qualquer mudança em um atualiza a tela.
  def index
    projects = Current.user.projects.order(:name).to_a
    return redirect_to new_project_path if projects.empty?
    snapshot = AllProjectsSnapshot.new(projects, Current.user)
    render inertia: "projects/show", props: {
      view: chosen_view,
      permission: snapshot.permission,
      project: InertiaRails.live(streams: projects) { AllProjectsSnapshot.new(projects, Current.user).to_h },
      openCardId: params[:card]&.to_i,
      history: -> { card_history(Card.where(project: projects), params[:card]) },
      today: Date.current.iso8601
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
      board = params.require(:board).permit(list_columns: [], stages: [ %i[name color] ]).to_h
      attrs[:board] = current_project.board.merge(board.transform_values { |v| v.is_a?(Hash) ? v.values : v })
    end
    current_project.update(attrs) ? redirect_back_or_to(project_path(current_project), notice: t("flash.saved")) : back_with_errors(current_project)
  end

  def destroy
    return deny! unless permission.can_admin?
    current_project.destroy!
    redirect_to root_path, notice: t("flash.project_removed")
  end

  private
    def chosen_view = VIEWS.include?(params[:view]) ? params[:view] : "quadro"

    # Histórico e comentários do card aberto, procurado só entre os cards visíveis.
    def card_history(cards, card_id)
      return { logs: [], comments: [] } if card_id.blank?
      card = cards.find_by(id: card_id)
      return { logs: [], comments: [] } unless card
      {
        logs: card.activity_logs.order(:seq).map { |l| ActivityLogPresenter.call(l) },
        comments: card.comments.includes(:user).map { |c| { id: c.id, body: c.body, at: c.created_at.iso8601, userId: c.user_id, userName: c.user.name, mine: c.user_id == Current.user.id } }
      }
    end
end
