class AreasController < ApplicationController
  # Gestor cria área na hora (seletor do Novo problema); renomear e remover só o admin.
  before_action(except: :create) { deny! unless permission.can_admin? }
  before_action(only: :create) { deny! unless permission.can_add_area? }

  def create
    area = current_project.areas.new(name: params.require(:name), position: current_project.areas.maximum(:position).to_i + 1)
    area.save ? redirect_back_or_to(settings_path(current_project, tab: "areas")) : back_with_errors(area)
  end

  def update
    area = current_project.areas.find(params[:id])
    area.update(params.permit(:name)) ? redirect_back_or_to(settings_path(current_project, tab: "areas")) : back_with_errors(area)
  end

  def destroy
    area = current_project.areas.find(params[:id])
    return redirect_back_or_to(settings_path(current_project, tab: "areas"), alert: t("flash.area_in_use")) if area.usage_count.positive?
    area.destroy!
    redirect_back_or_to settings_path(current_project, tab: "areas")
  end
end
