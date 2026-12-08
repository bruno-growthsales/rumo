# Importa uma planilha ICE em CSV: uma linha por ideia, agrupadas por problema.
class ImportsController < ApplicationController
  before_action { deny! unless permission.can_admin? }

  def create
    file = params.require(:file)
    result = IceImport.new(current_project, Current.user).call(file.read)
    if result.errors.any?
      redirect_back_or_to settings_path(current_project, tab: "projeto"), alert: t("flash.import_errors", count: result.errors.size, lines: result.errors.first(5).join(", "))
    else
      redirect_to project_path(current_project), notice: t("flash.imported", cards: result.cards, ideas: result.ideas)
    end
  rescue CSV::MalformedCSVError, ActionController::ParameterMissing
    redirect_back_or_to settings_path(current_project, tab: "projeto"), alert: t("flash.import_invalid")
  end

  def template
    send_data IceImport.template, filename: "rumo-ice.csv", type: "text/csv"
  end
end
