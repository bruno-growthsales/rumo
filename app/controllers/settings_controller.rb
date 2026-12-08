class SettingsController < ApplicationController
  TABS = %w[perfil avisos usuarios areas projeto].freeze
  ADMIN_TABS = %w[usuarios areas projeto].freeze

  def show
    tab = TABS.include?(params[:tab]) ? params[:tab] : "perfil"
    tab = "perfil" if ADMIN_TABS.include?(tab) && !permission.can_admin?
    project = current_project
    snapshot = ProjectSnapshot.new(project, Current.user)
    render inertia: "settings/show", props: {
      tab:,
      permission: permission.to_h,
      project: { id: project.id, name: project.name, iceMode: project.ice_mode, areas: project.areas.map { |a| { id: a.id, name: a.name, uses: a.usage_count } }, members: snapshot.members },
      roles: Membership::ROLES,
      colors: User::COLORS,
      notificationKinds: NotificationPreference::KINDS,
      preferences: NotificationPreference::KINDS.keys.to_h { |k| p = Current.user.preference(k); [ k, { bell: p.bell, mail: p.mail } ] },
      audit: InertiaRails.defer { { intact: project.activity_intact?, count: project.activity_logs.count } },
      templates: Project::TEMPLATES.keys
    }
  end
end
