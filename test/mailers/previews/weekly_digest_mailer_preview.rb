# Preview all emails at http://localhost:3000/rails/mailers/weekly_digest_mailer
class WeeklyDigestMailerPreview < ActionMailer::Preview
  # Preview this email at http://localhost:3000/rails/mailers/weekly_digest_mailer/weekly
  def weekly = WeeklyDigestMailer.weekly(person)

  # Mesmo resumo em inglês e em espanhol (o idioma só muda na memória, nada é salvo).
  def weekly_en = WeeklyDigestMailer.weekly(person.tap { it.locale = "en" })
  def weekly_es = WeeklyDigestMailer.weekly(person.tap { it.locale = "es" })

  private
    # Quem tem projeto (e, de preferência, cards abertos), para a prévia ter conteúdo.
    def person
      User.where(id: Card.open.where.not(owner_id: nil).select(:owner_id)).first || User.joins(:memberships).first || User.take
    end
end
