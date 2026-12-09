# Busca por trecho em cards, soluções e comentários de todos os projetos da pessoa.
class SearchesController < ApplicationController
  def show
    q = params[:q].to_s.strip
    return render json: [] if q.size < 2

    like = "%#{ActiveRecord::Base.sanitize_sql_like(q)}%"
    projects = Current.user.projects.select(:id)
    cards = Card.where(project_id: projects).where("cards.title ILIKE ?", like).includes(:project).limit(10)
    sols = Solution.kept.joins(:card).where(cards: { project_id: projects }).where("solutions.title ILIKE ?", like).includes(card: :project).limit(10)
    comments = Comment.joins(:card).where(cards: { project_id: projects }).where("comments.body ILIKE ?", like).includes(card: :project).limit(10)

    render json: cards.map { |c| hit("card", c, c.title) } +
                 sols.map { |s| hit("solution", s.card, s.title, solutionId: s.id) } +
                 comments.map { |m| hit("comment", m.card, m.body.truncate(100)) }
  end

  private
    def hit(type, card, text, extra = {})
      { type:, text:, cardId: card.id, cardTitle: card.title, projectId: card.project_id, projectName: card.project.name, **extra }
    end
end
