module RumoMcp
  class CreateTask < MCP::Tool
    tool_name "create_task"
    description "Create a task (card) in a project. It starts in the idea stage unless you pass stage (allowed when the project's lock_mode is warn or free, or its flow is tasks). Optionally set description, area, owner, due date, ICE on/off and a first subtask/idea."
    input_schema(
      properties: {
        project_id: { type: "integer" },
        title: { type: "string" },
        description: { type: "string", description: "Desired impact (problems flow) or task description" },
        area_id: { type: "integer" },
        owner_id: { type: "integer", description: "A member of the project" },
        due_date: { type: "string", format: "date", description: "YYYY-MM-DD" },
        first_subtask: { type: "string", description: "Title of a first idea/subtask" },
        stage: { type: %w[string integer], description: "0-4 or idea, planning, executing, measuring, finished (default idea; strict projects only accept idea)" },
        ice_enabled: { type: "boolean", description: "Turn ICE scoring on or off for this task (default: follow the project)" }
      },
      required: %w[project_id title]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context) { |api| api.create_task(**args) }
  end
end
