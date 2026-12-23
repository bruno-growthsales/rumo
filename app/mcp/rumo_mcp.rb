# Servidor MCP do Rumo: ferramentas para consultar, analisar e agir nas tarefas (cards)
# e as metas da empresa em nome de quem é dono do token. As regras ficam em TaskApi e
# StrategyApi; aqui só a descrição para a IA.
module RumoMcp
  INSTRUCTIONS = <<~TEXT.freeze
    Rumo organizes work as cards (problems or tasks) that move through stages:
    0 idea, 1 planning, 2 executing, 3 measuring, 4 finished (5 canceled).
    Each project has a flow: "problems" (stages ask for requirements) or "tasks" (no requirements),
    and a lock_mode: "strict" (a card only advances when its requirements are met; move_task reports
    what is missing), "warn" (a card may skip stages, but skipping requirements needs a reason) or
    "free" (cards move freely). Outside strict, create_task can start a card in any stage.
    Each project picks a prioritization method for ideas (list_projects: prioritization):
    "ice" (impact, confidence, ease from 1 to 10), "rice" (reach: people per period, integer;
    impact 1-10; confidence 1-10 read as a percentage; effort: person-weeks, decimal > 0;
    score = reach x impact x confidence% / effort, and the decision comes from the score's place
    in the project: top third start, middle wait, bottom skip), "matrix" (impact x effort: impact
    and ease from 1 to 10, cut at 6: quick win start, big bet and filler wait, avoid skip),
    "wsjf" (cost of delay / job size: impact is the business value, plus urgency and risk_reduction,
    each 1 to 10, divided by effort, decimal > 0; the decision comes from the score's place in the
    project, like RICE), "moscow" (a category per idea, moscow: must, should, could or wont; no
    numeric score: the score field is only the category's rank, must 4 to wont 1; must start,
    should and could wait, wont skip) or "none". Each task may turn its score on or off for itself (ice_enabled; null follows the project).
    Work breaks down as a single list of subtasks, at any depth. A subtask is a child task (parent_id):
    a full card of the same project (own stage, owner, area, dates, comments, history). In the app it
    is a checklist item: ticking it (set_subtask_done) finishes it in any flow, without the stage
    requirements; unticking sends it back to the stage it had. Create them with add_subtask (any
    depth: pass the subtask as task_id) or create_task with parent_id. Steps no longer exist: they
    became subtasks, and the old step tools were removed (old step ids are not card ids).
    Ideas are options for a problem (add_solution; remove_solution takes one off the list and restore_solution undoes it), scored with the project's method, shown in the idea and planning
    stages of the problems flow (in the tasks flow only on tasks with the score on). use_idea chooses one:
    it becomes a subtask (same title, keeps the score) and leaves the list of ideas; canceling that
    subtask returns the idea. In the problems flow, planning asks for at least one subtask from an
    idea with owner and due date, and executing asks for all of them finished.
    Before ideas, a problem can look for its root cause with the 5 Whys (problems flow): add_why builds
    a chain of up to 5 short "why?" answers, set_root_cause marks one as the root cause (unmarked, the
    last why counts), update_why and remove_why change it. get_task returns whys and root_cause. Projects
    with require_root_cause keep a problem in the idea stage until it has one (move_task reports it).
    A task's progress counts its subtasks (done when finished; canceled ones are left out).
    Every card has starts_on and due_date
    (measure_start/measure_end are only the measurement window of the problems flow).
    Before creating a task, find_similar shows open or recently finished tasks with a similar title
    or, in projects with AI on, the same meaning in other words (source: title or meaning);
    create_task and create_many also return similar (ids and titles) when they find some, without
    blocking: tell the user, and prefer updating the existing task when it is the same work.
    To lay out a plan, use create_many (refs link parents created in the same batch) and set_dates.
    Tasks can depend on each other (link_tasks / unlink_tasks): "blocks" links have a type
    (fs, ss, ff, sf) and lag_days, never form cycles and may cross projects you can edit;
    "relates" and "duplicates" only connect. A task with open predecessors is blocked
    (get_task: blocked_by): lock_mode strict keeps it from starting (or finishing, for ff/sf),
    warn asks for a reason, free only flags it. get_task also returns links and the earliest
    dates the dependencies allow (nothing moves by itself). get_gantt: a project's schedule, critical path
    and date conflicts; set_dates with push_dependents moves the successors that would conflict.
    Start with list_projects to learn ids, stages, areas and members.
    To follow the team, use team_status (per person: in progress, overdue, stale, latest health, load;
    or one person's summary for yesterday/week) and post_status_update (health on_track, at_risk or
    off_track and a short note). get_weekly_digest returns the same weekly digest people get by email on
    Monday (done, in progress, at risk, company goals with pace and projection), for you or a teammate. Tasks in executing with no activity for the project's stale days get
    an automatic request for a status update; posting one answers it.
    Every change is recorded in the project's tamper-evident history with origin "mcp" and
    respects the user's role in each project.

    Above the projects sit the company goals: pillars group objectives (e.g. "1,000 paying
    customers by Dec 2027"); each objective is measured by metrics with start value, target,
    due date and direction (up/down); child metrics are levers, and tasks linked to a metric
    are its initiatives. Start with list_objectives and get_objective (remaining, required vs
    current pace, projection, levers without initiatives); get_journey gives its timeline. Anyone in a project can read them;
    only strategists can change them (update_objective, update_metric; objective owners may also record readings).
    When you suggest goals, metrics or links, create them with proposed: true and one batch_id
    for the whole suggestion: people review them in the app and can undo the batch.
    Goal changes go to the company's own tamper-evident history, also with origin "mcp".

    Time is tracked automatically from the history: get_time_report gives days per stage
    (bottleneck), lead and cycle time, stale tasks and time per person without anyone starting
    a timer. The timer (start_timer/stop_timer, one running per person) is optional, for
    precision; tasks may carry estimate_hours (update_task) to compare with logged hours.

    Prompts (break_down_goal, plan_initiative, weekly_review, whats_missing) are ready-made
    routines built on these tools. Tokens marked as agent (scheduled routines) record origin "ai".
  TEXT

  TOOLS = [
    ListProjects, ListTasks, GetTask, Analyze, FindSimilar,
    CreateTask, CreateMany, UpdateTask, SetDates, GetGantt, LinkTasks, UnlinkTasks, MoveTask, CancelTask, ReopenTask, AddComment,
    AddSubtask, SetSubtaskDone, AddSolution, UseIdea, UpdateSolution, RemoveSolution, RestoreSolution, AddWhy, UpdateWhy, RemoveWhy, SetRootCause, GetTeamStatus, GetWeeklyDigest, PostStatusUpdate,
    ListObjectives, GetObjective, GetJourney, CreateObjective, UpdateObjective, CreateMetric, UpdateMetric, RecordMetric, LinkInitiative,
    AcceptProposed, UndoBatch,
    StartTimer, StopTimer, GetTimeReport
  ].freeze

  # Parâmetro fora do schema vira erro legível da ferramenta ("Invalid arguments"), em vez de
  # quebrar a assinatura do método e voltar como "Internal error".
  TOOLS.each { |tool| tool.input_schema(tool.input_schema.to_h.merge(additionalProperties: false)) }

  # Comandos prontos no cliente (só texto; as ferramentas conferem a permissão).
  PROMPTS = [ Prompts::BreakDownGoal, Prompts::PlanInitiative, Prompts::WeeklyReview, Prompts::WhatsMissing ].freeze

  module_function

  def server(user, base_url:)
    MCP::Server.new(
      name: "rumo", title: "Rumo", version: "1.0.0",
      instructions: INSTRUCTIONS, tools: TOOLS, prompts: PROMPTS,
      server_context: { api: TaskApi.new(user, base_url:), strategy: StrategyApi.new(user, base_url:), time: TimeApi.new(user), team: TeamApi.new(user, base_url:) }
    )
  end

  # Resposta em JSON (texto e estruturada). Erros de regra voltam como erro da ferramenta,
  # para a IA ler o motivo e tentar de outro jeito.
  def respond(server_context, api = :api)
    result = yield server_context[api]
    MCP::Tool::Response.new([ { type: "text", text: JSON.pretty_generate(result) } ], structured_content: result)
  rescue TaskApi::Error => e
    error(e.message)
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotDestroyed => e
    error(e.record.errors.full_messages.to_sentence.presence || e.message)
  end

  def error(message) = MCP::Tool::Response.new([ { type: "text", text: message } ], error: true)
end
