# A raiz só redireciona: para o primeiro projeto ou, sem nenhum, para criar um.
# A tela de novo projeto também mostra os convites pendentes.
class HomeController < ApplicationController
  def show
    # Mensagem de quem chegou aqui por redirecionamento (sair do projeto, recusar convite)
    flash.keep
    project = Current.user.projects.order(:name).first
    redirect_to project ? project_path(project) : new_project_path
  end
end
