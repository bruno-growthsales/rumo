# Pessoas do projeto. Convidar cria um convite pendente (e a conta, se não existir);
# a pessoa só entra depois de aceitar. A resposta e o que aparece na lista são os
# mesmos com ou sem conta, para não revelar quem já usa o Rumo.
class MembershipsController < ApplicationController
  before_action { deny! unless permission.can_admin? }
  # Limite por pessoa somando todos os projetos, já que qualquer um pode criar projeto
  rate_limit to: 20, within: 1.hour, only: :create, by: -> { Current.user.id },
    with: -> { redirect_back_or_to settings_path(current_project, tab: "usuarios"), alert: I18n.t("flash.invites_limited") }

  def create
    email = params.require(:email).to_s.strip.downcase
    user = User.find_by(email_address: email)
    created = false
    unless user
      user = User.create(email_address: email, name: params[:name].presence || email.split("@").first.capitalize, password: SecureRandom.base58(24), invite_password: true, locale: I18n.locale.to_s)
      return back_with_errors(user) unless user.persisted?
      created = true
    end
    invitation = current_project.invitations.new(user:, invited_by: Current.user, role: Membership::ROLES.include?(params[:role]) ? params[:role] : "colaborador", area_id: current_project.areas.find_by(id: params[:area_id])&.id)
    return back_with_errors(invitation) unless invitation.save
    # Com o e-mail desligado, quem tem a permissão dá o acesso na hora, com senha provisória.
    return grant_access(invitation) if params[:instant] == "1" && permission.can_instant_invite?

    # Conta nova define a senha antes; conta existente aceita ou recusa ao entrar
    mail = created ? PasswordsMailer.invite(user, current_project, Current.user) : NotificationsMailer.invited(user, current_project, Current.user)
    mail.deliver_later
    redirect_back_or_to settings_path(current_project, tab: "usuarios"), notice: t("flash.member_added", email:)
  end

  # Convite pendente vira acesso na hora (mesma regra do convite com senha provisória).
  def activate
    return deny! unless permission.can_instant_invite?
    grant_access(current_project.invitations.find(params[:id]))
  end

  def update
    membership = current_project.memberships.find(params[:id])
    membership.update(membership_params) ? redirect_back_or_to(settings_path(current_project, tab: "usuarios")) : back_with_errors(membership)
  end

  # Remove um membro ou cancela um convite pendente, sempre deste projeto.
  def destroy
    membership = Membership.where(project: current_project).find(params[:id])
    return redirect_back_or_to settings_path(current_project, tab: "usuarios"), alert: t("flash.last_admin") if membership.last_admin?
    membership.destroy!
    redirect_back_or_to settings_path(current_project, tab: "usuarios"), notice: t(membership.pending? ? "flash.invitation_canceled" : "flash.member_removed")
  end

  private
    # A senha volta uma vez só, no flash; conta que já tem senha entra com a dela.
    def grant_access(invitation)
      password = invitation.activate!
      email = invitation.user.email_address
      flash.inertia[:access] = { email:, password: } if password
      redirect_back_or_to settings_path(current_project, tab: "usuarios"), notice: t(password ? "flash.access_granted" : "flash.access_granted_existing", email:)
    end

    def membership_params
      attrs = {}
      attrs[:role] = params[:role] if Membership::ROLES.include?(params[:role])
      attrs[:area_id] = current_project.areas.find_by(id: params[:area_id])&.id if params.key?(:area_id)
      attrs
    end
end
