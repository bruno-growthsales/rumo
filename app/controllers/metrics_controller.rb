# Métricas de um objetivo e alavancas (métricas filhas).
class MetricsController < ApplicationController
  include StrategyAccess

  # Lista para escolher no card ("Métrica que move"); só JSON.
  def index
    render json: strategy.metric_choices.map { camel(it) }
  end

  def create
    strategy.create_metric(name: nil, target_value: nil, **fields(:metric, StrategyApi::METRIC_FIELDS + %w[objective_id]))
    done
  end

  def update
    strategy.update_metric(id: params[:id], **fields(:metric, StrategyApi::METRIC_FIELDS))
    done
  end

  # Métrica com leituras não sai (os números são histórico); proposta sai com elas.
  def destroy
    return deny! unless strategy.permission.can_edit?
    Metric.find(params[:id]).destroy!
    done(t("flash.metric_removed"))
  end
end
