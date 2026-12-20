# Segunda de manhã: resumo semanal por e-mail (WeeklyDigest) para quem deixou ligado.
# Uma vez por semana por pessoa (users.weekly_digest_on guarda a segunda já enviada); quem
# não tem nada na semana não recebe. Sem SMTP configurado, não manda e só registra no log.
class WeeklyDigestJob < ApplicationJob
  queue_as :default

  def perform(today: Date.current)
    unless SmtpSetting.deliverable?
      Rails.logger.info("[WeeklyDigestJob] sem SMTP configurado: resumo semanal não enviado")
      return
    end
    week = WeeklyDigest.week_of(today)
    User.where("weekly_digest_on IS NULL OR weekly_digest_on < ?", week).includes(:notification_preferences).find_each do |user|
      next unless user.preference("weekly_digest").mail
      next if WeeklyDigest.new(user, today:).empty?
      deliver(user, week, today)
    end
  end

  private
    # Marca a semana antes de mandar (só uma execução ganha a marca); se o envio falha, desfaz.
    def deliver(user, week, today)
      previous = user.weekly_digest_on
      claimed = User.where(id: user.id).where("weekly_digest_on IS NULL OR weekly_digest_on < ?", week).update_all(weekly_digest_on: week)
      return if claimed.zero?
      WeeklyDigestMailer.weekly(user, today:).deliver_now
    rescue *SmtpSetting::DELIVERY_ERRORS => e
      User.where(id: user.id, weekly_digest_on: week).update_all(weekly_digest_on: previous)
      Rails.logger.warn("[WeeklyDigestJob] falha ao enviar para o usuário #{user.id}: #{e.class}")
    end
end
