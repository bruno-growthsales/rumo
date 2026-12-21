module RumoMcp
  class UpdateObjective < MCP::Tool
    tool_name "update_objective"
    description "Change a company objective (needs the strategist permission): title, pillar, owner, due date or status. Send only the fields that change; due_on null clears the date. The objective's metrics keep their own due dates (update_metric)."
    input_schema(
      properties: {
        id: { type: "integer" },
        title: { type: "string" },
        pillar_id: { type: "integer" },
        owner_id: { type: "integer", description: "A person who belongs to some project" },
        due_on: { type: [ "string", "null" ], format: "date", description: "YYYY-MM-DD" },
        status: { type: "string", enum: Objective::STATUSES }
      },
      required: %w[id]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(server_context:, id:, **fields) = RumoMcp.respond(server_context, :strategy) { |api| api.update_objective(id:, **fields) }
  end
end
