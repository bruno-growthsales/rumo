class NotificationPreferencesController < ApplicationController
  def update
    kind = params.require(:kind)
    return head(:unprocessable_entity) unless NotificationPreference::KINDS.include?(kind)
    pref = Current.user.notification_preferences.find_or_initialize_by(kind:)
    pref.assign_attributes(NotificationPreference.defaults(kind)) if pref.new_record?
    pref.update!(params.permit(:bell, :mail))
    redirect_back_or_to root_path
  end
end
