module RumoMcp
  class RecordMetric < MCP::Tool
    tool_name "record_metric"
    description "Record a metric value on a date (defaults to today). Identify the metric by metric_id or by its exact name. Readings are never edited: to fix one, record again for the same date (the latest wins)."
    input_schema(
      properties: {
        value: { type: "number" },
        date: { type: "string", format: "date", description: "YYYY-MM-DD" },
        metric_id: { type: "integer" },
        metric_name: { type: "string" }
      },
      required: %w[value]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context, :strategy) { |api| api.record_metric(**args) }
  end
end
