# Administrador da instância (não de um projeto): cuida do que vale para todos, como o SMTP.
class AddSystemAdminToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :system_admin, :boolean, default: false, null: false
  end
end
