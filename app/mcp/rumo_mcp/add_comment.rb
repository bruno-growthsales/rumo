module RumoMcp
  class AddComment < MCP::Tool
    tool_name "add_comment"
    description "Comment on a task. Writing @Full Name of a project member notifies that person."
    input_schema(properties: { id: { type: "integer", description: "Task id" }, body: { type: "string" } }, required: %w[id body])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(id:, body:, server_context:) = RumoMcp.respond(server_context) { |api| api.add_comment(id:, body:) }
  end
end
