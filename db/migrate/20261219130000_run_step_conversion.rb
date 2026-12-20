# Passos e soluções em uso viram subtarefas (cards filhos). A regra fica em
# StepConversion (app/models), testada à parte. Roda depois de todas as migrações de
# colunas porque usa os modelos do app; recarrega as colunas antes. Rodar de novo não
# faz nada. A tabela steps fica vazia e sai num PR futuro junto com o modelo Step.
#
# Não tem volta automática: cada card criado leva registros no ActivityLog, que só
# acrescenta. Para voltar, restaure o backup de antes da migração.
class RunStepConversion < ActiveRecord::Migration[8.1]
  def up
    return unless defined?(StepConversion)
    ActiveRecord::Base.descendants.each(&:reset_column_information)
    StepConversion.run!
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "os cards criados têm histórico (ActivityLog só acrescenta); restaure o backup"
  end
end
