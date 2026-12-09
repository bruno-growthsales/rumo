# A própria participação no projeto: escolher a área ou sair.
# Qualquer membro pode sair, menos o último administrador.
class OwnMembershipsController < ApplicationController
  # Só a área: o tipo de cadastro continua com quem administra.
  def update
    membership = current_project.memberships.find_by!(user: Current.user)
    membership.update!(area: current_project.areas.find_by(id: params[:area_id]))
    redirect_back_or_to settings_path(current_project, tab: "perfil"), notice: t("flash.saved")
  end

  def destroy
    membership = current_project.memberships.find_by!(user: Current.user)
    return redirect_back_or_to settings_path(current_project, tab: "perfil"), alert: t("flash.last_admin") if membership.last_admin?
    membership.destroy!
    redirect_to root_path, notice: t("flash.left_project", project: current_project.name)
  end
end
