# Leitura manual de uma métrica, lançada na tela do objetivo.
class MetricReadingsController < ApplicationController
  include StrategyAccess

  def create
    r = params.require(:reading)
    strategy.record_metric(metric_id: params[:metric_id], value: r.require(:value), date: r[:read_on])
    done(t("flash.reading_recorded"))
  end
end
