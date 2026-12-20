# Esta migração rodava StepConversion aqui, no meio da fila, e quebrava em banco antigo:
# os modelos já esperam colunas de migrações posteriores (ex.: projects.prioritization).
# A conversão foi para 20261219130000_run_step_conversion, depois de todas as colunas.
# Banco que já converteu por aqui não perde nada: a conversão é idempotente.
class ConvertStepsToSubtasks < ActiveRecord::Migration[8.1]
  def up; end

  def down; end
end
