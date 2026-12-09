# Sair de um projeto por conta própria. Qualquer membro pode, menos o último administrador.
class OwnMembershipsController < ApplicationController
  def destroy
    membership = current_project.memberships.find_by!(user: Current.user)
    return redirect_back_or_to settings_path(current_project, tab: "perfil"), alert: t("flash.last_admin") if membership.last_admin?
    membership.destroy!
    redirect_to root_path, notice: t("flash.left_project", project: current_project.name)
  end
end
