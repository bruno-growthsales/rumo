class ApplicationController < ActionController::Base
  include Authentication
  allow_browser versions: :modern

  VIAS = %w[board list card quick decide do measure bi queue new_problem mobile import strategy team gantt settings].freeze
  # mcp, api e ai ficam fora: só o servidor as define, pelo token. O navegador não se passa por elas.

  around_action :switch_locale
  before_action :set_via
  # Erro reportado ao Sentry leva só o id de quem usava (sem e-mail nem nome).
  before_action { Sentry.set_user(id: Current.user.id) if authenticated? }

  inertia_share do
    shared = { locale: I18n.locale.to_s, locales: User::LOCALES }
    next shared.merge(signupOpen: Signup.open?, turnstileSiteKey: Turnstile.site_key) unless authenticated?

    user = Current.user
    projects = user.projects.order(:name)
    admin_ids = Permission.admin_project_ids(user)
    shared.merge(
      auth: { user: { id: user.id, name: user.name, email: user.email_address, initials: user.initials, avatarInitials: user.avatar_initials, autoInitials: user.auto_initials, avatarUrl: user.avatar_url, color: user.color, job: user.job, locale: user.locale, systemAdmin: user.system_admin? } },
      projects: projects.map { |p| { id: p.id, name: p.name, admin: admin_ids.include?(p.id) } },
      # O sino só pede a lista quando abre (prop opcional); em toda página vai só o
      # contador. Os dois saem do cache por pessoa (Notifications.cached).
      notifications: InertiaRails.optional { Notifications.cached(user, projects).all },
      unreadNotifications: -> { Notifications.cached(user, projects).unread_count },
      # Cronômetro aberto de quem está logado (um por pessoa), em qualquer projeto.
      timer: user.time_entries.running.includes(:card).first&.then { |e| { id: e.id, cardId: e.card_id, cardTitle: e.card.title, projectId: e.card.project_id, startedAt: e.started_at.iso8601 } },
      # Só o nome do projeto e de quem convidou: nada sobre os outros membros antes de aceitar
      invitations: user.invitations.includes(:project, :invited_by).order(:created_at).map { |m| { id: m.id, projectName: m.project.name, inviterName: m.invited_by&.name } }
    )
  end

  private
    # Idioma: o escolhido no perfil, senão o do navegador, senão pt-BR.
    def switch_locale(&action)
      I18n.with_locale(chosen_locale, &action)
    end

    def chosen_locale
      user_locale = authenticated? && Current.user.locale
      return user_locale if user_locale.present?
      accepted = request.headers["Accept-Language"].to_s.split(",").map { |l| l.split(";").first.strip }
      accepted.each do |lang|
        return lang if User::LOCALES.include?(lang)
        base = User::LOCALES.find { |l| l.split("-").first == lang.split("-").first }
        return base if base
      end
      I18n.default_locale
    end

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

    def deny!(message = t("flash.denied"))
      redirect_back_or_to root_path, alert: message
    end

    def back_with_errors(record)
      redirect_back_or_to root_path, inertia: { errors: record.errors.to_hash(true).transform_values(&:first) }
    end
end
