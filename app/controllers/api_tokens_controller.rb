# Tokens pessoais do MCP. O token em texto volta uma única vez, no flash.
class ApiTokensController < ApplicationController
  def create
    token, plain = ApiToken.issue!(Current.user, params.require(:name), agent: params[:agent] == "1")
    flash.inertia[:apiToken] = { id: token.id, token: plain }
    redirect_back_or_to root_path, notice: t("flash.api_token_created")
  rescue ActiveRecord::RecordInvalid => e
    back_with_errors(e.record)
  rescue ActionController::ParameterMissing
    redirect_back_or_to root_path, inertia: { errors: { name: t("errors.api_token_name") } }
  end

  def destroy
    Current.user.api_tokens.find(params[:id]).destroy!
    redirect_back_or_to root_path, notice: t("flash.api_token_revoked")
  end
end
