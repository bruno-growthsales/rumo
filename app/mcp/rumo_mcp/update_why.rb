module RumoMcp
  class UpdateWhy < MCP::Tool
    tool_name "update_why"
    description "Change the text of one why in a task's 5 Whys chain (id from get_task whys)."
    input_schema(properties: { id: { type: "integer" }, body: { type: "string" } }, required: %w[id body])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, body:, server_context:) = RumoMcp.respond(server_context) { |api| api.update_why(id:, body:) }
  end
end
