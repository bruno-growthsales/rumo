class ApplicationController < ActionController::Base
  include Authentication
  allow_browser versions: :modern

  VIAS = [ "Quadro", "Lista", "Cartão", "Abertura rápida", "Decidir", "Fazer", "Medir", "BI", "Pendências", "Novo problema", "Celular" ].freeze

  before_action :set_via

  inertia_share do
    next {} unless authenticated?

    user = Current.user
    projects = user.projects.order(:name)
    {
      auth: { user: { id: user.id, name: user.name, email: user.email_address, initials: user.initials, color: user.color, job: user.job } },
      projects: projects.map { |p| { id: p.id, name: p.name } },
      notifications: Notifications.new(user, projects).all
    }
  end

  private
    def set_via
      via = request.headers["X-Rumo-Via"].to_s
      Current.via = VIAS.include?(via) ? via : nil
    end

    def current_project
      @current_project ||= Current.user.projects.find(params[:project_id] || params[:id])
    end

    def permission
      @permission ||= Permission.new(Current.user, current_project)
    end

    def deny!(message = "Seu tipo de cadastro não permite essa mudança")
      redirect_back_or_to root_path, alert: message
    end

    def back_with_errors(record)
      redirect_back_or_to root_path, inertia: { errors: record.errors.to_hash(true).transform_values(&:first) }
    end
end
