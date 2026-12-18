# Itens propostos pela IA: aceitar (um item ou o lote), descartar um item ou desfazer o lote.
class ProposalsController < ApplicationController
  include StrategyAccess

  KINDS = { "objective" => :objective_ids, "metric" => :metric_ids, "link" => :link_ids }.freeze

  def accept
    strategy.accept_proposed(batch_id: params[:batch_id], **item)
    done(t("flash.proposal_accepted"))
  end

  def discard
    strategy.discard_proposed(**item)
    done(t("flash.proposal_discarded"))
  end

  def undo
    result = strategy.undo_batch(batch_id: params[:batch_id])
    done(t("flash.batch_undone", count: result[:removed]))
  end

  private
    def item
      key = KINDS[params[:kind]]
      key ? { key => [ params[:id].to_i ] } : {}
    end
end
