# SMTP configurado pela interface. Uma linha só (id = 1); a senha vai criptografada.
class CreateSmtpSettings < ActiveRecord::Migration[8.1]
  def change
    create_table :smtp_settings do |t|
      t.string :address
      t.integer :port, null: false, default: 587
      t.string :username
      t.text :password
      t.string :authentication, null: false, default: "plain"
      t.boolean :enable_starttls, null: false, default: true
      t.string :from_address
      t.references :updated_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.timestamps
      t.check_constraint "id = 1", name: "smtp_settings_singleton"
    end
  end
end
