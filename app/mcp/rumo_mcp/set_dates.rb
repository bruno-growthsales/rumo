module RumoMcp
  class SetDates < MCP::Tool
    tool_name "set_dates"
    description "Set start and/or due dates of several tasks in one transaction (all or nothing). Send only the dates to change; an empty string clears one. due_date cannot be before starts_on. " \
                "push_dependents: true also moves the open successors (blocking links) that would start before their dependencies allow to the earliest dates, keeping their duration (you must be able to edit them all); they come back in pushed."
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
        },
        push_dependents: { type: "boolean", description: "Move successors that would conflict (default false)" }
      },
      required: [ "items" ]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(items:, server_context:, push_dependents: false) = RumoMcp.respond(server_context) { |api| api.set_dates(items:, push_dependents:) }
  end
end
