module RumoMcp
  class ReopenTask < MCP::Tool
    tool_name "reopen_task"
    description "Reopen a canceled task in the idea stage."
    input_schema(properties: { id: { type: "integer" } }, required: [ "id" ])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:) = RumoMcp.respond(server_context) { |api| api.reopen_task(id:) }
  end
end
