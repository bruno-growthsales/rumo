class ProfilesController < ApplicationController
  def update
    user = Current.user
    attrs = params.permit(:name, :job, :color, :email_address, :password, :password_confirmation, :locale)
    attrs = attrs.except(:password, :password_confirmation) if attrs[:password].blank?
    attrs[:locale] = nil if attrs.key?(:locale) && attrs[:locale].blank?
    if user.update(attrs)
      I18n.locale = user.locale.presence || I18n.locale
      redirect_back_or_to root_path, notice: t("flash.profile_saved")
    else
      back_with_errors(user)
    end
  end
end
