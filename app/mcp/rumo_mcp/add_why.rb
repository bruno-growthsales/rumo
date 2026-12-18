module RumoMcp
  class AddWhy < MCP::Tool
    tool_name "add_why"
    description "Add the next \"why?\" to a task's 5 Whys chain (problems flow only, up to 5 per task, in order). Each why is a short sentence that answers \"why?\" about the previous one. Returns the why and the task's current root cause."
    input_schema(
      properties: { task_id: { type: "integer" }, body: { type: "string", description: "Short sentence" } },
      required: %w[task_id body]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(task_id:, body:, server_context:) = RumoMcp.respond(server_context) { |api| api.add_why(task_id:, body:) }
  end
end
