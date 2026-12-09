# Convites pendentes de quem está logado: aceitar dá acesso ao projeto, recusar apaga o convite.
class InvitationsController < ApplicationController
  def accept
    invitation.accept!
    redirect_to project_path(invitation.project), notice: t("flash.invitation_accepted", project: invitation.project.name)
  end

  def decline
    invitation.destroy!
    redirect_to root_path, notice: t("flash.invitation_declined")
  end

  private
    def invitation = @invitation ||= Current.user.invitations.find(params[:id])
end
