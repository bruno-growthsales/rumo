module RumoMcp
  class GetTimeReport < MCP::Tool
    tool_name "get_time_report"
    description "Time report derived automatically from the history (no timer needed): average days per stage (the slowest is the bottleneck), lead time (created to finished) and cycle time (entered executing to finished) of tasks finished in the period, stale open tasks (no activity for stale_days), executing days and timer hours per person, and estimated vs logged hours."
    input_schema(
      properties: {
        project_ids: { type: "array", items: { type: "integer" }, description: "Empty means all of the user's projects" },
        from: { type: "string", description: "YYYY-MM-DD (default: 90 days before to)" },
        to: { type: "string", description: "YYYY-MM-DD (default: today)" },
        person_id: { type: "integer", description: "Only tasks where this person is responsible or logged time" },
        stale_days: { type: "integer", description: "Days without activity to count as stale (default 14)" }
      }
    )
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(server_context:, project_ids: nil, from: nil, to: nil, person_id: nil, stale_days: nil)
      RumoMcp.respond(server_context, :time) { |api| api.report(project_ids:, from:, to:, person_id:, stale_days:) }
    end
  end
end
