# IA configurada pela interface. Uma linha só (id = 1); as chaves vão criptografadas.
class CreateAiSettings < ActiveRecord::Migration[8.1]
  def change
    create_table :ai_settings do |t|
      t.string :provider
      t.text :anthropic_api_key
      t.text :openrouter_api_key
      t.string :model_fast
      t.string :model_smart
      t.references :updated_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.timestamps
      t.check_constraint "id = 1", name: "ai_settings_singleton"
    end
  end
end
