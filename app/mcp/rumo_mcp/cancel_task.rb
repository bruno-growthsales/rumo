module RumoMcp
  class CancelTask < MCP::Tool
    tool_name "cancel_task"
    description "Cancel a task with a reason. With with_children: true its open child tasks (any depth) are canceled too. It can be reopened later with reopen_task."
    input_schema(properties: { id: { type: "integer" }, reason: { type: "string" }, with_children: { type: "boolean", description: "Also cancel open child tasks" } }, required: %w[id reason])
    annotations(read_only_hint: false, destructive_hint: true, idempotent_hint: false, open_world_hint: false)

    def self.call(id:, reason:, server_context:, with_children: false) = RumoMcp.respond(server_context) { |api| api.cancel_task(id:, reason:, with_children:) }
  end
end
