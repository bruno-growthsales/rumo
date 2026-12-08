class AddI18nBoardCommentsSearch < ActiveRecord::Migration[8.1]
  def change
    enable_extension "pg_trgm"

    # Idioma da interface: nil = automático (navegador).
    add_column :users, :locale, :string

    # Nomes e cores das etapas e colunas da lista, por projeto.
    add_column :projects, :board, :jsonb, null: false, default: {}

    create_table :comments do |t|
      t.references :card, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.text :body, null: false
      t.bigint :mentioned_user_ids, array: true, null: false, default: []
      t.timestamps
    end
    add_index :comments, :mentioned_user_ids, using: :gin

    # Busca por trecho de texto (ILIKE '%...%') com índice trigram.
    add_index :cards, :title, using: :gin, opclass: :gin_trgm_ops, name: "index_cards_on_title_trgm"
    add_index :solutions, :title, using: :gin, opclass: :gin_trgm_ops, name: "index_solutions_on_title_trgm"
    add_index :comments, :body, using: :gin, opclass: :gin_trgm_ops, name: "index_comments_on_body_trgm"
  end
end
