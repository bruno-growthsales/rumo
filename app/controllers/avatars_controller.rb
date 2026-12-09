# Serve a foto. A URL leva a versão, então o navegador pode guardar por bastante tempo.
class AvatarsController < ApplicationController
  def show
    # Só de quem divide projeto com a pessoa (ou a própria).
    id = params[:id].to_i
    shares = id == Current.user.id || Membership.accepted.where(user_id: id, project_id: Current.user.project_ids).exists?
    return head :not_found unless shares

    avatar = Avatar.find_by!(user_id: id)
    expires_in 1.year, public: false
    send_data avatar.data, type: avatar.content_type, disposition: "inline"
  end
end
