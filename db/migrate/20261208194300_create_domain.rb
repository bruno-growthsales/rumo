class CreateDomain < ActiveRecord::Migration[8.1]
  def change
    create_table :projects do |t|
      t.string :name, null: false
      # "media": nota ICE = média dos três critérios (0 a 10).
      # "produto": nota ICE = I × C × F (0 a 1000).
      t.string :ice_mode, null: false, default: "media"
      t.timestamps
    end

    create_table :areas do |t|
      t.references :project, null: false, foreign_key: true
      t.string :name, null: false
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :areas, %i[project_id name], unique: true

    create_table :memberships do |t|
      t.references :project, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.references :area, foreign_key: true
      t.string :role, null: false, default: "colaborador"
      t.timestamps
    end
    add_index :memberships, %i[project_id user_id], unique: true

    create_table :cards do |t|
      t.references :project, null: false, foreign_key: true
      t.references :creator, foreign_key: { to_table: :users }
      t.references :owner, foreign_key: { to_table: :users }
      t.references :area, foreign_key: true
      t.references :exec_area, foreign_key: { to_table: :areas }
      t.references :origin_card, foreign_key: { to_table: :cards }
      t.integer :stage, null: false, default: 0
      t.integer :position, null: false, default: 0
      # Ideia
      t.string :title, null: false
      t.string :impact
      # Planejamento
      t.string :kpi
      t.string :goal
      t.string :pivot
      t.date :measure_start
      t.date :measure_end
      # Execução
      t.text :impediments
      t.text :delivery
      # Medição e resultado
      t.text :evidence_data
      t.string :result_real
      t.string :hit
      t.text :learned
      t.string :cancel_reason
      t.timestamps
    end
    add_index :cards, %i[project_id stage position]

    create_table :solutions do |t|
      t.references :card, null: false, foreign_key: true
      t.string :title, null: false
      t.integer :impact, null: false, default: 0
      t.integer :confidence, null: false, default: 0
      t.integer :ease, null: false, default: 0
      t.string :evidence
      t.boolean :in_use, null: false, default: false
      t.boolean :done, null: false, default: false
      t.boolean :blocked, null: false, default: false
      t.date :starts_on
      t.date :due_on
      t.string :ready_criteria
      t.string :fallback_plan
      t.integer :position, null: false, default: 0
      t.timestamps
    end

    create_table :steps do |t|
      t.references :solution, null: false, foreign_key: true
      t.string :title, null: false
      t.boolean :done, null: false, default: false
      t.date :starts_on
      t.date :due_on
      t.integer :position, null: false, default: 0
      t.timestamps
    end

    # Uma solução ou um passo pode ter mais de um responsável.
    create_table :assignments do |t|
      t.references :assignable, polymorphic: true, null: false
      t.references :user, null: false, foreign_key: true
      t.timestamps
    end
    add_index :assignments, %i[assignable_type assignable_id user_id], unique: true, name: "index_assignments_unique"

    # Histórico só acrescenta. Cada registro carrega o hash do anterior.
    create_table :activity_logs do |t|
      t.references :project, null: false, foreign_key: true
      t.references :card, foreign_key: true
      t.references :solution, foreign_key: { on_delete: :nullify }
      t.references :actor, foreign_key: { to_table: :users }
      t.integer :seq, null: false
      t.string :actor_name, null: false
      t.string :kind, null: false
      t.string :what, null: false
      t.text :from_value
      t.text :to_value
      t.string :via
      t.integer :stage
      t.string :digest, null: false
      t.datetime :created_at, null: false
    end
    add_index :activity_logs, %i[project_id seq], unique: true

    create_table :notification_preferences do |t|
      t.references :user, null: false, foreign_key: true
      t.string :kind, null: false
      t.boolean :bell, null: false, default: true
      t.boolean :mail, null: false, default: false
      t.timestamps
    end
    add_index :notification_preferences, %i[user_id kind], unique: true

    create_table :notification_reads do |t|
      t.references :user, null: false, foreign_key: true
      t.string :key, null: false
      t.datetime :created_at, null: false
    end
    add_index :notification_reads, %i[user_id key], unique: true
  end
end
