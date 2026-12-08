class HomeController < ApplicationController
  def show
    project = Current.user.projects.order(:name).first
    if project
      redirect_to project_path(project)
    else
      redirect_to new_project_path
    end
  end
end
