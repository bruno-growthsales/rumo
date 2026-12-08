class PasswordsMailer < ApplicationMailer
  def reset(user)
    @user = user
    mail subject: "Rumo: criar uma nova senha", to: user.email_address
  end

  def invite(user, project)
    @user = user
    @project = project
    mail subject: "Você foi convidado para #{project.name} no Rumo", to: user.email_address
  end
end
