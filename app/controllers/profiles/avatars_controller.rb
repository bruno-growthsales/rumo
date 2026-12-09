# Foto da própria pessoa: envia ou remove.
class Profiles::AvatarsController < ApplicationController
  def update
    file = params[:avatar]
    return redirect_back_or_to(root_path, alert: t("flash.avatar_invalid")) unless file.respond_to?(:read)

    Current.user.replace_avatar!(file)
    redirect_back_or_to root_path, notice: t("flash.avatar_saved")
  rescue ActiveRecord::RecordInvalid
    redirect_back_or_to root_path, alert: t("flash.avatar_invalid")
  end

  def destroy
    Current.user.replace_avatar!(nil)
    redirect_back_or_to root_path, notice: t("flash.avatar_removed")
  end
end
