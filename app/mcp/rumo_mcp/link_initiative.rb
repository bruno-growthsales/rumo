module RumoMcp
  class LinkInitiative < MCP::Tool
    tool_name "link_initiative"
    description "Link a task (card id from list_tasks) to a metric it promises to move, making it an initiative of that metric/lever. Use proposed: true and batch_id when suggesting."
    input_schema(
      properties: {
        card_id: { type: "integer" },
        metric_id: { type: "integer" },
        proposed: { type: "boolean" },
        batch_id: { type: "string" }
      },
      required: %w[card_id metric_id]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context, :strategy) { |api| api.link_initiative(**args) }
  end
end
