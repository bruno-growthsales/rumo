# Exporta o histórico inteiro com a cadeia de hashes e uma assinatura HMAC do último hash.
# Quem recebe confere com: bin/rails rumo:verify[arquivo.json]
class ActivityExportsController < ApplicationController
  before_action { deny! unless permission.can_admin? }

  def show
    send_data JSON.pretty_generate(ActivityExport.new(current_project).to_h),
              filename: "rumo-historico-#{current_project.id}-#{Date.current.iso8601}.json", type: "application/json"
  end
end
