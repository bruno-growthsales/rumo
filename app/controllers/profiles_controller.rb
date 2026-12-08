class ProfilesController < ApplicationController
  def update
    user = Current.user
    attrs = params.permit(:name, :job, :color, :email_address, :password, :password_confirmation)
    attrs = attrs.except(:password, :password_confirmation) if attrs[:password].blank?
    if user.update(attrs)
      redirect_back_or_to root_path, notice: "Perfil salvo"
    else
      back_with_errors(user)
    end
  end
end
