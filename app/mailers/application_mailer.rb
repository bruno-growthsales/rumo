class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAIL_FROM", "Rumo <no-reply@rumo.localhost>")
  layout "mailer"
end
