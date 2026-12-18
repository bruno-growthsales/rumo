module RumoMcp
  class AcceptProposed < MCP::Tool
    tool_name "accept_proposed"
    description "Accept proposed items: a whole batch (batch_id) and/or single items by id. Only do this when the person asked you to."
    input_schema(
      properties: {
        batch_id: { type: "string" },
        objective_ids: { type: "array", items: { type: "integer" } },
        metric_ids: { type: "array", items: { type: "integer" } },
        link_ids: { type: "array", items: { type: "integer" } }
      }
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context, :strategy) { |api| api.accept_proposed(**args) }
  end
end
