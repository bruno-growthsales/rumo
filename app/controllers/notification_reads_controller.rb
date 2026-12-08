class NotificationReadsController < ApplicationController
  def create
    keys = Array(params[:keys]).map(&:to_s).first(200)
    now = Time.current
    rows = keys.map { |key| { user_id: Current.user.id, key:, created_at: now } }
    NotificationRead.insert_all(rows, unique_by: %i[user_id key]) if rows.any?
    redirect_back_or_to root_path
  end
end
