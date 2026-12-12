# Quem pode dar acesso na hora, com senha provisória, sem depender do e-mail.
class AddInstantInviteToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :instant_invite, :boolean, default: false, null: false
  end
end
