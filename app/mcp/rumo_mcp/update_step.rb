module RumoMcp
  class UpdateStep < MCP::Tool
    tool_name "update_step"
    description "Deprecated alias (steps are now subtasks): change a subtask by its card id. title renames, due_on/starts_on set its dates (empty string clears), assignee_ids sets the owner (the first member), done ticks it (like set_subtask_done). Prefer update_task and set_subtask_done."
    input_schema(
      properties: {
        id: { type: "integer", description: "The subtask (card) id" },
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
