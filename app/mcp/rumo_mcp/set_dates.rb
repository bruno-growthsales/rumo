module RumoMcp
  class SetDates < MCP::Tool
    tool_name "set_dates"
    description "Set start and/or due dates of several tasks in one transaction (all or nothing). Send only the dates to change; an empty string clears one. due_date cannot be before starts_on."
    input_schema(
      properties: {
        items: {
          type: "array", maxItems: TaskApi::MANY_LIMIT,
          items: {
            type: "object",
            properties: {
              id: { type: "integer" },
              starts_on: { type: "string", description: "YYYY-MM-DD or empty" },
              due_date: { type: "string", description: "YYYY-MM-DD or empty" }
            },
            required: [ "id" ]
          }
        }
      },
      required: [ "items" ]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(items:, server_context:) = RumoMcp.respond(server_context) { |api| api.set_dates(items:) }
  end
end
