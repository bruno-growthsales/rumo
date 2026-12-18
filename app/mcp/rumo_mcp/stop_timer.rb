module RumoMcp
  class StopTimer < MCP::Tool
    tool_name "stop_timer"
    description "Stop the user's running timer and report the logged time."
    input_schema(properties: {})
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:) = RumoMcp.respond(server_context, :time, &:stop_timer)
  end
end
