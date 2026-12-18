module RumoMcp
  class SetRootCause < MCP::Tool
    tool_name "set_root_cause"
    description "Mark one why (id from get_task whys) as the task's root cause; only one per task. root false unmarks it, and the last why counts as the root cause again. Projects with require_root_cause only let a problem leave the idea stage with a root cause."
    input_schema(properties: { id: { type: "integer" }, root: { type: "boolean", description: "Default true" } }, required: [ "id" ])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:, root: true) = RumoMcp.respond(server_context) { |api| api.set_root_cause(id:, root:) }
  end
end
