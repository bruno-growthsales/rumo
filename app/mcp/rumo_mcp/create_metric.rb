module RumoMcp
  class CreateMetric < MCP::Tool
    tool_name "create_metric"
    description "Create a metric for an objective (objective_id) or a lever under another metric (parent_id). Direction up means bigger is better; down means smaller is better. Use proposed: true and batch_id when suggesting."
    input_schema(
      properties: {
        name: { type: "string" },
        objective_id: { type: "integer" },
        parent_id: { type: "integer", description: "Parent metric: makes this one a lever of it" },
        unit: { type: "string", description: "E.g. customers, %, R$" },
        start_value: { type: "number" },
        target_value: { type: "number" },
        start_on: { type: "string", format: "date" },
        due_on: { type: "string", format: "date", description: "Defaults to the objective's due date" },
        direction: { type: "string", enum: Metric::DIRECTIONS },
        proposed: { type: "boolean" },
        batch_id: { type: "string" }
      },
      required: %w[name target_value]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context, :strategy) { |api| api.create_metric(**args) }
  end
end
