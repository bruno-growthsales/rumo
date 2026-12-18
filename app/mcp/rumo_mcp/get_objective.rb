module RumoMcp
  class GetObjective < MCP::Tool
    tool_name "get_objective"
    description "Full dashboard of one company objective: each metric with current value, remaining, required pace per week vs current pace, projected arrival date, reading series, levers (child metrics) and the initiatives (tasks) linked to each, levers without any initiative and recent history."
    input_schema(properties: { id: { type: "integer" } }, required: [ "id" ])
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:) = RumoMcp.respond(server_context, :strategy) { |api| api.objective(id) }
  end
end
