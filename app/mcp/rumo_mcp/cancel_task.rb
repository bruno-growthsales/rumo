module RumoMcp
  class CancelTask < MCP::Tool
    tool_name "cancel_task"
    description "Cancel a task with a reason. It can be reopened later with reopen_task."
    input_schema(properties: { id: { type: "integer" }, reason: { type: "string" } }, required: %w[id reason])
    annotations(read_only_hint: false, destructive_hint: true, idempotent_hint: false, open_world_hint: false)

    def self.call(id:, reason:, server_context:) = RumoMcp.respond(server_context) { |api| api.cancel_task(id:, reason:) }
  end
end
