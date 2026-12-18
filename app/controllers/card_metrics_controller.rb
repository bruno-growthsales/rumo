# Liga um card (iniciativa) a uma métrica que ele promete mover, ou desfaz a ligação.
class CardMetricsController < ApplicationController
  include StrategyAccess

  def create
    strategy.link_initiative(card_id: params.require(:card_id), metric_id: params.require(:metric_id))
    done
  end

  def destroy
    strategy.unlink_initiative(id: params[:id].to_i)
    done
  end
end
