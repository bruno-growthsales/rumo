module RumoMcp
  class AddStep < MCP::Tool
    tool_name "add_step"
    description "Deprecated alias of add_subtask (steps are now subtasks). card_id: the card that gets it; solution_id: an idea in use (the subtask goes inside the idea's subtask). assignee_ids sets the owner (the first member); due_on is the subtask's due_date. Returns the subtask."
    input_schema(
      properties: {
        card_id: { type: "integer", description: "Task or subtask" },
        solution_id: { type: "integer", description: "Idea in use" },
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
