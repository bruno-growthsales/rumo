class ProjectsController < ApplicationController
  VIEWS = %w[quadro decidir fazer medir bi equipe cronograma].freeze

  def show
    project = current_project
    # Metas é da empresa, fora de projeto: lembra o projeto aberto para o seletor e o menu de lá.
    session[:last_project] = project.id
    render inertia: "projects/show", props: {
      view: chosen_view,
      permission: permission.to_h,
      project: InertiaRails.live(project) { with_gantt(ProjectSnapshot.new(project, Current.user).to_h, [ project ]) },
      openCardId: params[:card]&.to_i,
      history: -> { card_history(project.cards, params[:card]) },
      # Projetos onde dá pra criar problema, com as áreas de cada um (seletor do Novo problema).
      createIn: -> { creatable_projects },
      # Tempo (seção do BI): só calculado na tela do BI.
      timeReport: -> { time_report([ project ]) },
      today: Date.current.iso8601,
      # Opções do editor de colunas e cores (botão ao lado de Kanban/Lista)
      boardOptions: { stageColors: Project::STAGE_COLORS, listColumns: Project::LIST_COLUMNS }
    }
  end

  # "Todos os projetos" (/projects/todos): a mesma página do projeto, com um projeto virtual
  # que junta só os projetos em que a pessoa é membro aceito (Current.user.projects).
  # ?p=1,2 escolhe quais juntar (fica guardado na sessão); ?p= vazio volta a juntar todos.
  # Escuta o canal de cada um deles, então qualquer mudança em um atualiza a tela.
  def index
    mine = Current.user.projects.order(:name).to_a
    return redirect_to new_project_path if mine.empty?
    # Guarda a escolha e volta para o endereço limpo, que as outras telas também usam.
    if params.key?(:p)
      session[:combined] = params[:p].to_s.split(",").map(&:to_i).uniq
      return redirect_to all_projects_path(params[:view], card: params[:card].presence)
    end
    session[:last_project] = "todos"
    chosen = mine.select { |p| Array(session[:combined]).include?(p.id) }
    projects = chosen.presence || mine
    combined = chosen.any? && chosen.size < mine.size ? chosen.map(&:id) : []
    snapshot = AllProjectsSnapshot.new(projects, Current.user, combined: combined.any?)
    render inertia: "projects/show", props: {
      view: chosen_view,
      permission: snapshot.permission,
      project: InertiaRails.live(streams: projects) { with_gantt(AllProjectsSnapshot.new(projects, Current.user, combined: combined.any?).to_h, projects) },
      combined:,
      openCardId: params[:card]&.to_i,
      history: -> { card_history(Card.where(project: projects), params[:card]) },
      createIn: -> { creatable_projects },
      timeReport: -> { time_report(projects) },
      today: Date.current.iso8601,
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
    attrs = params.permit(:name, :ice_mode, :flow, :prioritization, :lock_mode, :status_stale_days, :require_root_cause, :ai_enabled, :ai_monthly_limit_usd).to_h
    if params[:board].present?
      board = params.require(:board).permit(list_columns: [], stages: [ %i[name color] ], column_names: Project::LIST_COLUMNS, ice_names: Project::ICE_KEYS).to_h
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
      Permission.creatable_projects(Current.user).select("projects.*, memberships.role AS member_role").includes(:areas).order(:name).map do |p|
        { id: p.id, name: p.name, flow: p.flow, anyStage: p.free_stages?, canAddArea: Permission.new(Current.user, p, role: p.member_role).can_add_area?, areas: p.areas.map { |a| { id: a.id, name: a.name } } }
      end
    end

    def chosen_view = VIEWS.include?(params[:view]) ? params[:view] : "quadro"

    # Cronograma: caminho crítico e conflitos de datas, só na tela do Gantt. Vai junto do
    # projeto para atualizar no tempo real com os cards.
    def with_gantt(snapshot, projects)
      return snapshot unless chosen_view == "cronograma"
      snapshot.merge(gantt: Gantt.new(Card.where(project: projects)).to_client)
    end

    # Período do BI em dias (30, 90 ou 365), contado até hoje.
    def time_report(projects)
      return nil unless chosen_view == "bi"
      days = [ 30, 90, 365 ].include?(params[:days].to_i) ? params[:days].to_i : TimeReport::DEFAULT_DAYS
      TimeReport.new(projects, from: Date.current - days).to_client.merge(days:)
    end

    # Histórico e comentários do card aberto, procurado só entre os cards visíveis.
    def card_history(cards, card_id)
      return { logs: [], comments: [] } if card_id.blank?
      card = cards.find_by(id: card_id)
      return { logs: [], comments: [] } unless card
      {
        statuses: StatusUpdate.where(card:).order(created_at: :desc, id: :desc).limit(50).map(&:to_h),
        logs: card.activity_logs.order(:seq).map { |l| ActivityLogPresenter.call(l) },
        comments: card.comments.includes(:user).map { |c| { id: c.id, body: c.body, at: c.created_at.iso8601, userId: c.user_id, userName: c.user.name, mine: c.user_id == Current.user.id } },
        timeEntries: card.time_entries.order(started_at: :desc).limit(50).map(&:to_h)
      }
    end
end
