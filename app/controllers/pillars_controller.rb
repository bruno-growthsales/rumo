# Pilares das metas da empresa: só quem é strategist mexe.
class PillarsController < ApplicationController
  include StrategyAccess

  before_action { deny! unless strategy.permission.can_edit? }

  def create
    Pillar.create!(name: params.require(:pillar).require(:name))
    done
  end

  def update
    Pillar.find(params[:id]).update!(name: params.require(:pillar).require(:name))
    done
  end

  # Os objetivos do pilar ficam, sem pilar.
  def destroy
    Pillar.find(params[:id]).destroy!
    done(t("flash.pillar_removed"))
  end
end
