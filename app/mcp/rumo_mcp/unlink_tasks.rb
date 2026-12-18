module RumoMcp
  class UnlinkTasks < MCP::Tool
    tool_name "unlink_tasks"
    description "Remove a link between two tasks, by link id (from get_task) or by the pair of task ids (either direction)."
    input_schema(properties: { id: { type: "integer" }, from_id: { type: "integer" }, to_id: { type: "integer" } })
    annotations(read_only_hint: false, destructive_hint: true, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:, id: nil, from_id: nil, to_id: nil)
      RumoMcp.respond(server_context) { |api| api.unlink_tasks(id:, from_id:, to_id:) }
    end
  end
end
