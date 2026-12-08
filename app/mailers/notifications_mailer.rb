class NotificationsMailer < ApplicationMailer
  def deadlines(user, items)
    @user = user
    @items = items
    mail subject: "Rumo: #{Fmt.plural(items.size, 'prazo pede', 'prazos pedem')} atenção", to: user.email_address
  end
end
