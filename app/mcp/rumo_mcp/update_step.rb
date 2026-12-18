module RumoMcp
  class UpdateStep < MCP::Tool
    tool_name "update_step"
    description "Change a step (of a task, subtask or solution): rename, set assignees or dates (empty string clears a date), or mark done/not done. Send only what changes; every change goes to the history."
    input_schema(
      properties: {
        id: { type: "integer" },
        title: { type: "string" },
        done: { type: "boolean" },
        assignee_ids: { type: "array", items: { type: "integer" } },
        starts_on: { type: "string", description: "YYYY-MM-DD" }, due_on: { type: "string", description: "YYYY-MM-DD" }
      },
      required: [ "id" ]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:, **args) = RumoMcp.respond(server_context) { |api| api.update_step(id:, **args) }
  end
end
