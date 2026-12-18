# Servidor MCP do Rumo: ferramentas para consultar, analisar e agir nas tarefas (cards)
# em nome de quem é dono do token. A regra fica em TaskApi; aqui só a descrição para a IA.
module RumoMcp
  INSTRUCTIONS = <<~TEXT.freeze
    Rumo organizes work as cards (problems or tasks) that move through stages:
    0 idea, 1 planning, 2 executing, 3 measuring, 4 finished (5 canceled).
    Each project has a flow: "problems" (stages ask for requirements) or "tasks" (no requirements),
    and a lock_mode: "strict" (a card only advances when its requirements are met; move_task reports
    what is missing), "warn" (a card may skip stages, but skipping requirements needs a reason) or
    "free" (cards move freely). Outside strict, create_task can start a card in any stage.
    Projects with ice_enabled prioritize ideas/subtasks with ICE (impact, confidence, ease from 1 to 10);
    each task may turn ICE on or off for itself (ice_enabled).
    Cards have subtasks (called ideas in the idea stage and solutions afterwards) with assignees,
    dates and steps. Start with list_projects to learn ids, stages, areas and members.
    Every change is recorded in the project's tamper-evident history with origin "mcp" and
    respects the user's role in each project.
  TEXT

  TOOLS = [
    ListProjects, ListTasks, GetTask, Analyze,
    CreateTask, UpdateTask, MoveTask, CancelTask, ReopenTask, AddComment,
    AddSubtask, UpdateSubtask, SetStepDone
  ].freeze

  module_function

  def server(user, base_url:)
    MCP::Server.new(
      name: "rumo", title: "Rumo", version: "1.0.0",
      instructions: INSTRUCTIONS, tools: TOOLS,
      server_context: { api: TaskApi.new(user, base_url:) }
    )
  end

  # Resposta em JSON (texto e estruturada). Erros de regra voltam como erro da ferramenta,
  # para a IA ler o motivo e tentar de outro jeito.
  def respond(server_context)
    result = yield server_context[:api]
    MCP::Tool::Response.new([ { type: "text", text: JSON.pretty_generate(result) } ], structured_content: result)
  rescue TaskApi::Error => e
    error(e.message)
  rescue ActiveRecord::RecordInvalid => e
    error(e.record.errors.full_messages.to_sentence)
  end

  def error(message) = MCP::Tool::Response.new([ { type: "text", text: message } ], error: true)
end
