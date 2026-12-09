class SettingsController < ApplicationController
  TABS = %w[perfil avisos usuarios areas quadro projeto historico].freeze
  ADMIN_TABS = %w[usuarios areas quadro projeto historico].freeze
  PER_PAGE = 50

  def show
    tab = TABS.include?(params[:tab]) ? params[:tab] : "perfil"
    tab = "perfil" if ADMIN_TABS.include?(tab) && !permission.can_admin?
    project = current_project
    render inertia: "settings/show", props: {
      tab:,
      permission: permission.to_h,
      project: { id: project.id, name: project.name, iceMode: project.ice_mode, board: project.board_payload,
                 areas: project.areas.map { |a| { id: a.id, name: a.name, uses: a.usage_count } }, members: ProjectSnapshot.new(project, Current.user).members,
                 invitations: permission.can_admin? ? invitations(project) : [] },
      roles: Membership::ROLES,
      colors: User::COLORS,
      stageColors: Project::STAGE_COLORS,
      listColumns: Project::LIST_COLUMNS,
      notificationKinds: NotificationPreference::KINDS,
      preferences: NotificationPreference::KINDS.index_with { |k| p = Current.user.preference(k); { bell: p.bell, mail: p.mail } },
      audit: InertiaRails.defer { { intact: project.activity_intact?, count: project.activity_logs.count, head: project.activity_head&.digest } },
      log: -> { tab == "historico" ? history_page(project) : nil },
      templates: Project::TEMPLATES
    }
  end

  private
    # Convite pendente mostra só o e-mail digitado (normalizado) e o tipo de cadastro:
    # nome, cor e cargo de quem já tem conta não podem aparecer antes do aceite.
    def invitations(project)
      project.invitations.includes(:user).order(:created_at).map { |m| { id: m.id, email: m.user.email_address, role: m.role } }
    end

    # Histórico do projeto, do mais novo para o mais antigo, paginado.
    def history_page(project)
      page = [ params[:page].to_i, 1 ].max
      scope = project.activity_logs.reorder(seq: :desc).includes(:card)
      total = scope.count
      { entries: scope.offset((page - 1) * PER_PAGE).limit(PER_PAGE).map { |l| ActivityLogPresenter.call(l) }, page:, pages: (total / PER_PAGE.to_f).ceil, total: }
    end
end
