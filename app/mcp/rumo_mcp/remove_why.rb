module RumoMcp
  class RemoveWhy < MCP::Tool
    tool_name "remove_why"
    description "Remove one why from a task's 5 Whys chain; the ones below move up. The removal stays in the history."
    input_schema(properties: { id: { type: "integer" } }, required: [ "id" ])
    annotations(read_only_hint: false, destructive_hint: true, idempotent_hint: false, open_world_hint: false)

    def self.call(id:, server_context:) = RumoMcp.respond(server_context) { |api| api.remove_why(id:) }
  end
end
