# Quem pode dar acesso na hora, com senha provisória, sem depender do e-mail; e se a senha
# da conta ainda é a gerada pelo convite (ninguém a conhece, então pode virar provisória).
class AddInstantInviteToUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :instant_invite, :boolean, default: false, null: false
    add_column :users, :invite_password, :boolean, default: false, null: false
    # Contas que já existem: nasceram de um convite pendente e nunca foram usadas.
    execute <<~SQL
      UPDATE users SET invite_password = TRUE
      WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.user_id = users.id)
        AND NOT EXISTS (SELECT 1 FROM memberships m WHERE m.user_id = users.id AND m.accepted_at IS NOT NULL)
        AND EXISTS (SELECT 1 FROM memberships m WHERE m.user_id = users.id AND m.created_at <= users.created_at + INTERVAL '1 minute')
    SQL
  end

  def down
    remove_column :users, :invite_password
    remove_column :users, :instant_invite
  end
end
