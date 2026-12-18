module RumoMcp
  class AddSubtask < MCP::Tool
    tool_name "add_subtask"
    description "Add a subtask to a task: a child task (full card of the same project, with its own stage, owner, dates, steps and subtasks, at any depth). Optionally pass owner, dates, description and a checklist of steps. Same as create_task with parent_id. For ideas/solutions use add_solution."
    input_schema(
      properties: {
        task_id: { type: "integer", description: "The parent task" },
        title: { type: "string" },
        owner_id: { type: "integer" },
        starts_on: { type: "string", description: "YYYY-MM-DD" }, due_date: { type: "string", description: "YYYY-MM-DD" },
        description: { type: "string" },
        steps: { type: "array", items: { type: "string" }, description: "Checklist step titles, in order" }
      },
      required: %w[task_id title]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context) { |api| api.add_subtask(**args) }
  end
end
