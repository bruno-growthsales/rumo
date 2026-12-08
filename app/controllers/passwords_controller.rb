class PasswordsController < ApplicationController
  allow_unauthenticated_access
  before_action :set_user_by_token, only: %i[edit update]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_password_path, alert: "Muitas tentativas. Tente de novo em alguns minutos." }

  def new
    render inertia: "auth/forgot"
  end

  def create
    if user = User.find_by(email_address: params[:email_address])
      PasswordsMailer.reset(user).deliver_later
    end
    redirect_to new_session_path, notice: "Se o e-mail estiver cadastrado, enviamos o link para criar uma nova senha."
  end

  def edit
    render inertia: "auth/reset", props: { token: params[:token] }
  end

  def update
    if @user.update(params.permit(:password, :password_confirmation))
      @user.sessions.destroy_all
      redirect_to new_session_path, notice: "Senha alterada. Entre com a nova senha."
    else
      redirect_to edit_password_path(params[:token]), inertia: { errors: @user.errors.to_hash(true).transform_values(&:first) }
    end
  end

  private
    def set_user_by_token
      @user = User.find_by_password_reset_token!(params[:token])
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      redirect_to new_password_path, alert: "O link expirou ou é inválido. Peça um novo."
    end
end
