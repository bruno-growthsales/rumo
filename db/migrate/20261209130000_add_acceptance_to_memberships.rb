# Convite com aceite: a pessoa só entra no projeto depois de aceitar.
class AddAcceptanceToMemberships < ActiveRecord::Migration[8.1]
  def change
    add_column :memberships, :accepted_at, :datetime
    add_reference :memberships, :invited_by, foreign_key: { to_table: :users, on_delete: :nullify }

    # Quem já estava nos projetos continua dentro, aceito desde que entrou
    reversible { |dir| dir.up { execute "UPDATE memberships SET accepted_at = created_at" } }
  end
end
