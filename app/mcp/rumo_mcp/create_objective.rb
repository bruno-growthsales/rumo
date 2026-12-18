module RumoMcp
  class CreateObjective < MCP::Tool
    tool_name "create_objective"
    description "Create a company objective (needs the strategist permission). When you are suggesting it, send proposed: true and a batch_id shared by everything you create together, so a person can accept it or undo the whole batch."
    input_schema(
      properties: {
        title: { type: "string", description: "E.g. 1,000 paying customers by Dec 2027" },
        pillar_id: { type: "integer" },
        pillar: { type: "string", description: "Pillar name; created if it does not exist" },
        owner_id: { type: "integer", description: "A person who belongs to some project" },
        due_on: { type: "string", format: "date", description: "YYYY-MM-DD" },
        status: { type: "string", enum: Objective::STATUSES },
        proposed: { type: "boolean" },
        batch_id: { type: "string" }
      },
      required: %w[title]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context, :strategy) { |api| api.create_objective(**args) }
  end
end
