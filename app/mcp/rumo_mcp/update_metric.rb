module RumoMcp
  class UpdateMetric < MCP::Tool
    tool_name "update_metric"
    description "Change a metric or lever (needs the strategist permission): name, unit, start value, target, start and due dates, direction or parent metric. Send only the fields that change. Readings are not edited here: record_metric adds a new one."
    input_schema(
      properties: {
        id: { type: "integer" },
        name: { type: "string" },
        unit: { type: "string" },
        start_value: { type: "number" },
        target_value: { type: "number" },
        start_on: { type: [ "string", "null" ], format: "date" },
        due_on: { type: [ "string", "null" ], format: "date", description: "YYYY-MM-DD" },
        direction: { type: "string", enum: Metric::DIRECTIONS },
        parent_id: { type: [ "integer", "null" ], description: "Parent metric: makes this one a lever of it" }
      },
      required: %w[id]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(server_context:, id:, **fields) = RumoMcp.respond(server_context, :strategy) { |api| api.update_metric(id:, **fields) }
  end
end
