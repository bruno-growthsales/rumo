class RegistrationsController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_registration_path, alert: I18n.t("flash.rate_limited") }

  def new
    return redirect_to root_path if authenticated?
    render inertia: "auth/signup"
  end

  def create
    user = User.new(params.permit(:name, :email_address, :password).merge(locale: I18n.locale.to_s))
    if user.save
      start_new_session_for user
      redirect_to new_project_path, notice: t("flash.account_created")
    else
      redirect_to new_registration_path, inertia: { errors: user.errors.to_hash(true).transform_values(&:first) }
    end
  end
end
