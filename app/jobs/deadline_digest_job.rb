# Todo dia de manhã: e-mail com os prazos de quem pediu aviso por e-mail.
class DeadlineDigestJob < ApplicationJob
  queue_as :default

  def perform(today: Date.current)
    User.includes(:notification_preferences).find_each do |user|
      next unless user.preference("prazo").mail
      items = Notifications.new(user, user.projects, today:).deadlines
      NotificationsMailer.deadlines(user, items).deliver_now if items.any?
    end
  end
end
