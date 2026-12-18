# Metas da empresa (acima dos projetos): pilares, objetivos, métricas em árvore (alavancas),
# leituras das métricas (só acrescenta), ligação card ↔ métrica e o histórico próprio,
# encadeado por hash como o dos projetos.
class CreateStrategy < ActiveRecord::Migration[8.1]
  def change
    # Quem pode editar as metas da empresa (todo membro de algum projeto pode ler).
    add_column :users, :strategist, :boolean, default: false, null: false

    create_table :pillars do |t|
      t.string :name, null: false
      t.integer :position, default: 0, null: false
      t.timestamps
    end

    create_table :objectives do |t|
      t.references :pillar, foreign_key: true
      t.references :owner, foreign_key: { to_table: :users }
      t.string :title, null: false
      t.date :due_on
      t.string :status, null: false, default: "on_track"
      t.integer :position, default: 0, null: false
      # Criado pela IA e ainda não aceito; o lote permite desfazer de uma vez.
      t.boolean :proposed, null: false, default: false
      t.string :batch_id, index: true
      t.timestamps
    end

    create_table :metrics do |t|
      t.references :objective, foreign_key: true
      t.references :parent, foreign_key: { to_table: :metrics }
      t.string :name, null: false
      t.string :unit
      t.decimal :start_value, precision: 20, scale: 4, null: false, default: 0
      t.decimal :target_value, precision: 20, scale: 4, null: false
      t.date :start_on
      t.date :due_on
      t.string :direction, null: false, default: "up"
      t.boolean :proposed, null: false, default: false
      t.string :batch_id, index: true
      t.timestamps
    end

    create_table :metric_readings do |t|
      t.references :metric, null: false, foreign_key: true
      t.references :author, foreign_key: { to_table: :users }
      t.string :author_name, null: false
      t.decimal :value, precision: 20, scale: 4, null: false
      t.date :read_on, null: false
      t.string :via
      t.datetime :created_at, null: false
      t.index %i[metric_id read_on]
    end

    create_table :card_metrics do |t|
      t.references :card, null: false, foreign_key: true
      t.references :metric, null: false, foreign_key: true
      t.boolean :proposed, null: false, default: false
      t.string :batch_id, index: true
      t.timestamps
      t.index %i[card_id metric_id], unique: true
    end

    create_table :strategy_logs do |t|
      t.integer :seq, null: false, index: { unique: true }
      t.bigint :objective_id, index: true
      # Projeto do card (ligações card ↔ métrica): quem não está no projeto não vê o registro.
      t.bigint :project_id
      # Registro de item ainda proposto: só aparece para quem edita as metas.
      t.boolean :proposed, null: false, default: false
      t.string :subject_type, null: false
      t.bigint :subject_id
      t.string :label
      t.string :what, null: false
      t.text :from_value
      t.text :to_value
      t.bigint :actor_id, index: true
      t.string :actor_name, null: false
      t.string :via
      t.string :digest, null: false
      t.datetime :created_at, null: false
    end
  end
end
