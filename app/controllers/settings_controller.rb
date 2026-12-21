class SettingsController < ApplicationController
  TABS = %w[perfil avisos usuarios areas quadro projeto historico sistema].freeze
  ADMIN_TABS = %w[usuarios areas quadro projeto historico].freeze
  PER_PAGE = 50

  def show
    tab = TABS.include?(params[:tab]) ? params[:tab] : "perfil"
    tab = "perfil" if ADMIN_TABS.include?(tab) && !permission.can_admin?
    # A aba Sistema vale para a instância toda: só admin do sistema vê, em qualquer projeto.
    system_admin = Current.user.system_admin?
    tab = "perfil" if tab == "sistema" && !system_admin
    project = current_project
    render inertia: "settings/show", props: {
      tab:,
      systemAdmin: system_admin,
      instantInvite: permission.can_instant_invite?,
      permission: permission.to_h,
      project: { id: project.id, name: project.name, iceMode: project.ice_mode, prioritization: project.prioritization, flow: project.flow, lockMode: project.lock_mode, staleDays: project.status_stale_days, board: project.board_payload,
                 requireRootCause: project.require_root_cause,
                 areas: project.areas.map { |a| { id: a.id, name: a.name, uses: a.usage_count } }, members: ProjectSnapshot.new(project, Current.user).members,
                 invitations: permission.can_admin? ? invitations(project) : [] },
      roles: Membership::ROLES,
      colors: User::COLORS,
      stageColors: Project::STAGE_COLORS,
      listColumns: Project::LIST_COLUMNS,
      notificationKinds: NotificationPreference::KINDS,
      mailOnlyKinds: NotificationPreference::MAIL_ONLY,
      preferences: NotificationPreference::KINDS.index_with { |k| p = Current.user.preference(k); { bell: p.bell, mail: p.mail } },
      audit: InertiaRails.defer { { intact: project.activity_intact?, count: project.activity_logs.count, head: project.activity_head&.digest } },
      log: -> { tab == "historico" ? history_page(project) : nil },
      templates: Project::TEMPLATES,
      flows: Project::FLOWS,
      lockModes: Project::LOCK_MODES,
      prioritizations: Prioritization::METHODS,
      # Tokens do MCP da própria pessoa (só nome e uso; o token em si não volta).
      apiTokens: Current.user.api_tokens.order(:created_at).map(&:to_h),
      mcpUrl: "#{request.base_url}/mcp",
      # IA só aparece com chave na instância, e o consumo só para quem administra.
      ai: Ai.available? && permission.can_admin? ? ai_payload(project) : nil
    }.merge(system_admin ? { smtp: smtp_payload, aiSystem: ai_system_payload } : {})
  end

  private
    def ai_payload(project)
      { enabled: project.ai_enabled?, limitUsd: project.ai_monthly_limit_usd, **Ai::Budget.new(project).to_h }
    end

    # Sem a senha: o cliente só sabe se ela existe (passwordSet).
    def smtp_payload
      { source: SmtpSetting.source, setting: SmtpSetting.current&.to_h, authentications: SmtpSetting::AUTHENTICATIONS }
    end

    # IA da instância sem as chaves: só de onde vem cada uma (interface, ambiente, nenhuma).
    def ai_system_payload
      { source: AiSetting.source, setting: AiSetting.current&.to_h, available: Ai.available?, providers: Ai::PROVIDERS,
        keys: AiSetting.key_sources, defaults: Ai::PROVIDERS.index_with { |p| Ai::Config.default_models(p) } }
    end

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
