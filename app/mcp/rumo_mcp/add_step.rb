module RumoMcp
  class AddStep < MCP::Tool
    tool_name "add_step"
    description "Add a step (checklist item) to a task or subtask (card_id) or to an idea/solution (solution_id); send exactly one. Optional assignees and dates. Steps do not nest: to go deeper, turn the step into a subtask (step_to_subtask)."
    input_schema(
      properties: {
        card_id: { type: "integer", description: "Task or subtask" },
        solution_id: { type: "integer", description: "Idea or solution" },
        title: { type: "string" },
        assignee_ids: { type: "array", items: { type: "integer" } },
        starts_on: { type: "string", description: "YYYY-MM-DD" }, due_on: { type: "string", description: "YYYY-MM-DD" }
      },
      required: %w[title]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context) { |api| api.add_step(**args) }
  end
end
