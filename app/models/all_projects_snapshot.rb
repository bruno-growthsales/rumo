# "Todos os projetos": um projeto virtual com os cards de todos os projetos em que a pessoa
# é membro aceito, no formato do ProjectSnapshot, para reaproveitar as mesmas telas.
# Cada card leva o projectId; priorização e permissões vêm do escopo do projeto dele
# (`projects`), e no servidor cada ação continua passando pela Permission daquele projeto.
class AllProjectsSnapshot
  # combined: só alguns projetos escolhidos; o nome da tela vira o deles.
  def initialize(projects, user, today: Date.current, combined: false)
    @projects = projects
    @combined = combined
    @snapshots = projects.map { |p| ProjectSnapshot.new(p, user, today:) }
    @permissions = projects.map { |p| Permission.new(user, p) }
  end

  def to_h
    parts = @snapshots.map(&:to_h)
    {
      id: 0,
      all: true,
      name: @combined ? @projects.map(&:name).to_sentence : I18n.t("projects.all"),
      # Só um padrão: o cliente usa o modo do projeto de cada card.
      iceMode: Project.new.ice_mode,
      # A tela mostra a nota se algum projeto prioriza; e vira lista de tarefas se todos forem tarefas.
      prioritization: parts.find { |h| h[:prioritization] != "none" }&.dig(:prioritization) || "none",
      prio: Project.new.prio_payload,
      flow: parts.all? { |h| h[:flow] == "tasks" } ? "tasks" : "problems",
      # Só um padrão: o cliente usa o modo de trava do projeto de cada card.
      lockMode: Project.new.lock_mode,
      # Só um padrão: o cliente usa os dias de cada projeto para "parado".
      staleDays: Project.new.status_stale_days,
      # Cada projeto pode ter nomes e cores próprios nas etapas; juntos, valem os padrões.
      board: Project.new.board_payload,
      areas: parts.flat_map { |h| h[:areas] },
      # A mesma pessoa em vários projetos aparece uma vez (filtros e avatares).
      members: parts.flat_map { |h| h[:members] }.uniq { |m| m[:id] }.sort_by { |m| m[:name].downcase },
      cards: parts.flat_map { |h| h[:cards] },
      projects: @snapshots.map(&:scope)
    }
  end

  # Permissão da tela inteira: cria se puder criar em algum projeto. Ordem manual e papel
  # não fazem sentido juntando projetos; mover e editar valem por card.
  def permission
    { role: nil, admin: false, manager: false, canCreate: @permissions.any?(&:can_create?), canMove: @permissions.any?(&:can_move?), canCancel: false }
  end
end
