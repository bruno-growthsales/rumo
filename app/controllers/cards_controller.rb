class CardsController < ApplicationController
  FIELDS = %i[title impact area_id exec_area_id owner_id kpi goal pivot measure_start measure_end impediments delivery evidence_data result_real hit learned starts_on due_date parent_id ice_enabled estimate_hours].freeze

  before_action :set_card, except: %i[create reorder similar]

  def create
    project = Current.user.projects.find(params[:project_id])
    return deny! unless Permission.new(Current.user, project).can_create?
    return deny! unless parent_allowed?(params[:parent_id])

    idea = params[:idea].presence&.permit(:title, :impact, :confidence, :ease, :evidence)
    card = project.create_card!(params.permit(:title, :impact, :area_id, :origin_card_id, :owner_id, :starts_on, :due_date, :stage, :ice_enabled, :parent_id), creator: Current.user, idea:)
    # "Todos os projetos" volta para lá; "Salvar e criar ideias" abre o modal rápido do card novo.
    todos = params[:back] == "todos"
    # Subtarefa criada na hora (Enter no card pai): fica na mesma tela, com o pai aberto.
    if card.parent_id
      redirect_back_or_to project_path(project, card: card.parent_id)
    # Nas tarefas, "Salvar e criar subtarefas" abre o painel, onde ficam Subtarefas e Passos.
    elsif params[:then] == "quick" && !project.tasks?
      flash.inertia[:quick] = card.id
      redirect_to todos ? all_projects_path : project_path(project), notice: t("flash.card_created")
    else
      redirect_to todos ? all_projects_path(card: card.id) : project_path(project, card: card.id), notice: t("flash.card_created")
    end
  rescue ActiveRecord::RecordInvalid => e
    back_with_errors(e.record)
  end

  def update
    return deny! unless permission.can_edit?(@card)
    return deny! unless parent_allowed?(params[:parent_id])
    @card.update(params.permit(*FIELDS)) ? redirect_back_or_to(project_path(@card.project)) : back_with_errors(@card)
  end

  # Gantt: arrastar a barra muda início e prazo pela mesma regra do set_dates do MCP.
  # push=1 empurra as sucessoras que ficariam antes do que as dependências permitem.
  def dates
    item = params.permit(:starts_on, :due_date).to_h.merge("id" => @card.id)
    TaskApi.new(Current.user).set_dates(items: [ item ], push_dependents: ActiveModel::Type::Boolean.new.cast(params[:push]))
    redirect_back_or_to project_path(@card.project, view: "cronograma")
  rescue TaskApi::Denied => e
    deny!(e.message)
  rescue TaskApi::Error => e
    redirect_back_or_to project_path(@card.project), alert: e.message
  rescue ActiveRecord::RecordInvalid => e
    back_with_errors(e.record)
  end

  def move
    return deny! unless permission.can_move?(@card)
    before = @card.stage_number
    target = params.require(:stage).to_i
    reached = @card.move_to!(target, reason: params[:reason])
    flash.inertia[:moved] = { cardId: @card.id, from: before, to: reached } if reached != before
    if reached == target
      redirect_back_or_to project_path(@card.project), notice: t("flash.moved", stage: @card.stage_name)
    else
      # Recusa por requisito: o cliente abre o modal rápido do card mostrando o que falta.
      flash.inertia[:refused] = { cardId: @card.id, to: target } if @card.missing.any?
      redirect_back_or_to project_path(@card.project)
    end
  rescue Card::ReasonRequired => e
    # Modo aviso: o cliente pede a justificativa e manda de novo.
    flash.inertia[:refused] = { cardId: @card.id, to: target, reason: true, missing: e.missing }
    redirect_back_or_to project_path(@card.project)
  end

  def cancel
    return deny! unless permission.can_cancel?(@card)
    return redirect_back_or_to(project_path(@card.project)) if @card.canceled?
    @card.cancel!(params[:reason], with_children: params[:children].present?)
    # O aviso vem com "Desfazer" no cliente (como a mudança de etapa).
    flash.inertia[:canceled] = { cardId: @card.id, message: t("flash.card_canceled") }
    redirect_back_or_to project_path(@card.project)
  end

  # Com undo, volta para a etapa em que o card estava ao ser cancelado.
  def reopen
    return deny! unless permission.can_cancel?(@card)
    undo = params[:undo].present?
    @card.reopen!(to: undo ? @card.stage_before_cancel : 0)
    notice = undo ? t("flash.card_restored", stage: @card.stage_name) : t("flash.card_reopened")
    redirect_back_or_to project_path(@card.project), notice:
  end

  # Caixinha da subtarefa: marcada vai para Finalizado; desmarcada volta para a etapa de antes.
  def check
    return deny! unless permission.can_check?(@card)
    @card.check!(ActiveModel::Type::Boolean.new.cast(params.fetch(:done, !@card.finished?)))
    redirect_back_or_to project_path(@card.project)
  end

  # Ordem das subtarefas de um card (irmãs), com os ids na nova ordem.
  def reorder_children
    return deny! unless permission.can_edit?(@card)
    @card.reorder_children!(params[:ids])
    redirect_back_or_to project_path(@card.project)
  end

  # Ordem manual dentro de uma coluna: recebe os ids na nova ordem.
  def reorder
    project = Current.user.projects.find(params[:project_id])
    return deny! unless Permission.new(Current.user, project).manager?
    ids = Array(params[:ids]).map(&:to_i)
    Card.transaction do
      project.cards.where(id: ids).find_each { |c| c.update_columns(position: ids.index(c.id), updated_at: Time.current) }
    end
    project.touch
    InertiaRails::LiveBroadcast.broadcast_later(project)
    redirect_back_or_to project_path(project)
  end

  # "Já existe algo parecido?": até 3 cards do projeto parecidos com q, pelo título e, com
  # IA ligada, pelo sentido (Card.find_similar). except: o card que não conta (o pai, ao
  # criar uma subtarefa). Não impede criar.
  def similar
    return head(:forbidden) unless permission.member?
    found = Card.find_similar(current_project, params[:q], except: params[:except].to_s.to_i)
    render json: found.map { |m| c = m.card; { id: c.id, title: c.title, stage: c.stage_number, stageName: c.stage_name, projectId: c.project_id, parentId: c.parent_id, source: m.source } }
  end

  private
    # Pendurar um card em outro pede poder editar o pai, buscado só nos projetos da pessoa.
    # Pai de outro projeto ainda é barrado pela validação do Card.
    def parent_allowed?(parent_id)
      return true if parent_id.blank?
      parent = Card.where(project: Current.user.projects).find_by(id: parent_id)
      !!parent && Permission.new(Current.user, parent.project).can_edit?(parent)
    end

    def set_card
      @card = Card.where(project: Current.user.projects).find(params[:id])
      @current_project = @card.project
    end
end
