module RumoMcp
  class AddSubtask < MCP::Tool
    tool_name "add_subtask"
    description "Add a subtask at any depth: task_id (or parent_id) is the card that gets it, which may itself be a subtask. A subtask is a child task (full card of the same project, with its own stage, owner, dates, subtasks and history); in the app it is a checklist item that expands. Optionally pass owner, dates, description and titles of subtasks to create inside it. Same as create_task with parent_id."
    input_schema(
      properties: {
        task_id: { type: "integer", description: "The card that gets the subtask (task or subtask)" },
        parent_id: { type: "integer", description: "Same as task_id" },
        title: { type: "string" },
        owner_id: { type: "integer" },
        starts_on: { type: "string", description: "YYYY-MM-DD" }, due_date: { type: "string", description: "YYYY-MM-DD" },
        description: { type: "string" },
        subtasks: { type: "array", items: { type: "string" }, description: "Titles of subtasks to create inside this one, in order" },
        steps: { type: "array", items: { type: "string" }, description: "Old name of subtasks (accepted the same way)" }
      },
      required: %w[title]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context) { |api| api.add_subtask(**args) }
  end
end
