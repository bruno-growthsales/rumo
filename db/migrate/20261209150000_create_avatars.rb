# Foto de perfil no próprio Postgres: já chega pequena (o navegador reduz) e entra no backup do banco.
class CreateAvatars < ActiveRecord::Migration[8.1]
  def change
    create_table :avatars do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :content_type, null: false
      t.binary :data, null: false
      t.timestamps
    end
    # Versão no usuário: monta a URL sem carregar os bytes da foto.
    add_column :users, :avatar_version, :string
  end
end
