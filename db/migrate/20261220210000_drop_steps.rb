# Os passos viraram subtarefas (20261219130000_run_step_conversion) e a tabela ficou vazia.
# Só DDL e SQL: modelos do app podem esperar colunas de migrações posteriores.
# O histórico dos passos (step.*, step.converted) fica no ActivityLog, que só acrescenta.
class DropSteps < ActiveRecord::Migration[8.1]
  def up
    # Passo que sobrou não foi convertido: apagar perderia dados. Migre antes com a versão
    # que ainda tem StepConversion.
    left = select_value("SELECT count(*) FROM steps").to_i
    raise "steps ainda tem #{left} passo(s) sem converter; rode a conversão antes" if left.positive?

    execute "DELETE FROM assignments WHERE assignable_type = 'Step'"
    drop_table :steps
  end

  # Volta só a estrutura, vazia (os passos já são subtarefas).
  def down
    create_table :steps do |t|
      t.references :solution, foreign_key: true
      t.string :title, null: false
      t.boolean :done, null: false, default: false
      t.date :starts_on
      t.date :due_on
      t.integer :position, null: false, default: 0
      t.timestamps
      t.references :card, foreign_key: true
      t.check_constraint "num_nonnulls(card_id, solution_id) = 1", name: "steps_card_or_solution"
    end
  end
end
