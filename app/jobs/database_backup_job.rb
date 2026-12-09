# Todo dia de madrugada: backup do banco principal. Sem BACKUP_S3_BUCKET não faz
# nada, para quem usa o backup do Postgres gerenciado.
class DatabaseBackupJob < ApplicationJob
  queue_as :default

  # Uma tentativa a mais depois de 10 minutos (rede ou storage fora do ar).
  retry_on DatabaseBackup::Error, Aws::Errors::ServiceError, wait: 10.minutes, attempts: 2

  def perform
    return Rails.logger.warn("Backup desligado: defina BACKUP_S3_BUCKET") unless DatabaseBackup.configured?
    key = DatabaseBackup.new.call
    Rails.logger.info("Backup enviado: #{key}")
  end
end
