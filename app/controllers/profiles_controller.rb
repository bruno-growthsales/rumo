class ProfilesController < ApplicationController
  def update
    user = Current.user
    attrs = params.permit(:name, :job, :color, :email_address, :password, :password_confirmation, :locale, :avatar_initials)
    attrs = attrs.except(:password, :password_confirmation) if attrs[:password].blank?
    attrs[:locale] = nil if attrs.key?(:locale) && attrs[:locale].blank?
    if user.update_profile(attrs, params[:password_challenge])
      # Senha nova derruba as outras sessões abertas; esta continua.
      user.sessions.where.not(id: Current.session).destroy_all if user.saved_change_to_password_digest?
      I18n.locale = user.locale.presence || I18n.locale
      redirect_back_or_to root_path, notice: t("flash.profile_saved")
    else
      back_with_errors(user)
    end
  end
end
