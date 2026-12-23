module RumoMcp
  class CreateTask < MCP::Tool
    tool_name "create_task"
    description "Create a task (card) in a project. It starts in the idea stage unless you pass stage (allowed when the project's lock_mode is warn or free, or its flow is tasks). With parent_id it becomes a child task of that card (same project; project_id may be omitted). Optionally set description, area, owner, start and due dates, score on/off and a first subtask (tasks flow: a child task) or idea (problems flow). To create a whole tree at once, use create_many. When similar tasks already exist (open or recently finished; by title, or by meaning in projects with AI on), the result also has similar: up to 3 of them (id, title, stage, source); the task is created anyway."
    input_schema(
      properties: {
        project_id: { type: "integer", description: "Required unless parent_id is given" },
        parent_id: { type: "integer", description: "Make it a child task of this task (any depth)" },
        title: { type: "string" },
        description: { type: "string", description: "Desired impact (problems flow) or task description" },
        area_id: { type: "integer" },
        owner_id: { type: "integer", description: "A member of the project" },
        starts_on: { type: "string", format: "date", description: "Start date, YYYY-MM-DD" },
        due_date: { type: "string", format: "date", description: "Due date, YYYY-MM-DD (not before starts_on)" },
        first_subtask: { type: "string", description: "Title of a first subtask (tasks flow) or idea (problems flow)" },
        stage: { type: %w[string integer], description: "0-4 or idea, planning, executing, measuring, finished (default idea; strict projects only accept idea)" },
        ice_enabled: { type: "boolean", description: "Turn the idea score on or off for this task (default: follow the project)" }
      },
      required: %w[title]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context) { |api| api.create_task(**args) }
  end
end
