class PasswordsController < ApplicationController
  allow_unauthenticated_access
  before_action :set_user_by_token, only: %i[edit update]
  include TurnstileProtection
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_password_path, alert: I18n.t("flash.rate_limited") }
  protect_with_turnstile only: :create, back: :new_password_path

  def new
    render inertia: "auth/forgot"
  end

  def create
    if user = User.find_by(email_address: params[:email_address])
      PasswordsMailer.reset(user).deliver_later
    end
    redirect_to new_session_path, notice: t("flash.reset_sent")
  end

  def edit
    render inertia: "auth/reset", props: { token: params[:token] }
  end

  def update
    if @user.update(params.permit(:password, :password_confirmation))
      @user.sessions.destroy_all
      redirect_to new_session_path, notice: t("flash.password_changed")
    else
      redirect_to edit_password_path(params[:token]), inertia: { errors: @user.errors.to_hash(true).transform_values(&:first) }
    end
  end

  private
    def set_user_by_token
      # Aceita o link de "esqueci a senha" e o do convite de conta nova.
      @user = User.find_by_token_for(:invitation, params[:token]) || User.find_by_password_reset_token!(params[:token])
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      redirect_to new_password_path, alert: t("flash.reset_invalid")
    end
end
