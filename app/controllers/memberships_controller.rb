# Pessoas do projeto. Convidar cria a conta (se não existir) e manda o link para definir senha.
class MembershipsController < ApplicationController
  before_action { deny! unless permission.can_admin? }

  def create
    email = params.require(:email).to_s.strip.downcase
    user = User.find_by(email_address: email)
    created = false
    unless user
      user = User.create(email_address: email, name: params[:name].presence || email.split("@").first.capitalize, password: SecureRandom.base58(24))
      return back_with_errors(user) unless user.persisted?
      created = true
    end
    membership = current_project.memberships.new(user:, role: params[:role].presence || "colaborador", area_id: params[:area_id].presence)
    return back_with_errors(membership) unless membership.save

    PasswordsMailer.invite(user, current_project).deliver_later if created
    redirect_back_or_to settings_path(current_project, tab: "usuarios"), notice: created ? "Convite enviado para #{email}" : "#{user.name} entrou no projeto"
  end

  def update
    membership = current_project.memberships.find(params[:id])
    membership.update(membership_params) ? redirect_back_or_to(settings_path(current_project, tab: "usuarios")) : back_with_errors(membership)
  end

  def destroy
    membership = current_project.memberships.find(params[:id])
    if membership.admin? && current_project.memberships.where(role: "admin").count == 1
      return redirect_back_or_to settings_path(current_project, tab: "usuarios"), alert: "O projeto precisa de pelo menos um administrador"
    end
    membership.destroy!
    redirect_back_or_to settings_path(current_project, tab: "usuarios"), notice: "Removido do projeto"
  end

  private
    def membership_params
      attrs = {}
      attrs[:role] = params[:role] if Membership::ROLES.key?(params[:role])
      attrs[:area_id] = current_project.areas.find_by(id: params[:area_id])&.id if params.key?(:area_id)
      attrs
    end
end
