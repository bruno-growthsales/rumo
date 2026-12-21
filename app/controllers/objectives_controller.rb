# Metas da empresa (/metas): pilares, objetivos e o painel de cada objetivo.
class ObjectivesController < ApplicationController
  include StrategyAccess

  before_action :require_reader!, only: %i[index show]

  def index
    render inertia: "strategy/index", props: {
      strategy: InertiaRails.live(Strategy::STREAM) { camel(strategy.overview) },
      projectId: home_project_id,
      allProjects: all_projects?
    }
  end

  def show
    id = params[:id]
    strategy.objective(id)
    render inertia: "strategy/show", props: {
      objective: InertiaRails.live(Strategy::STREAM) { camel(strategy.objective(id)) },
      # Jornada: metas, leituras e marcos dos cards ligados, numa linha do tempo. Atualiza pelo
      # mesmo canal das metas: leituras, mudanças da estratégia e o histórico dos cards ligados.
      journey: InertiaRails.live(Strategy::STREAM) { camel(strategy.journey(id)) },
      canEdit: strategy.permission.can_edit?,
      pillars: Pillar.order(:position, :id).map { |p| { id: p.id, name: p.name } },
      people: -> { strategy.permission.can_edit? ? strategy.people : [] },
      # Cards que podem virar iniciativa: os abertos dos projetos da pessoa.
      cards: -> { strategy.permission.can_edit? ? open_cards : [] },
      projectId: home_project_id,
      allProjects: all_projects?,
      today: Date.current.iso8601
    }
  end

  def create
    o = strategy.create_objective(title: nil, **fields(:objective, StrategyApi::OBJECTIVE_FIELDS))
    redirect_back_or_to objective_path(o[:id]), notice: t("flash.saved")
  end

  def update
    strategy.update_objective(id: params[:id], **fields(:objective, StrategyApi::OBJECTIVE_FIELDS))
    done
  end

  def destroy
    return deny! unless strategy.permission.can_edit?
    Objective.find(params[:id]).destroy!
    redirect_to objectives_path, notice: t("flash.objective_removed")
  end

  private
    def require_reader!
      redirect_to new_project_path unless strategy.permission.can_read?
    end

    # As Configurações e o seletor de projeto do cabeçalho pedem um projeto concreto.
    # O projeto que a pessoa tinha aberto (ou "Todos os projetos"); sem histórico, o primeiro por nome.
    def home_project_id
      last = session[:last_project]
      mine = Current.user.projects
      (last.is_a?(Integer) && mine.exists?(id: last) && last) || mine.order(:name).pick(:id)
    end

    def all_projects? = session[:last_project] == "todos"

    def open_cards
      Card.open.where(project: Current.user.projects).includes(:project).order(:project_id, :position, :id).limit(500)
        .map { |c| { id: c.id, title: c.title, projectName: c.project.name } }
    end
end
