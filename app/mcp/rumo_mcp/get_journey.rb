module RumoMcp
  class GetJourney < MCP::Tool
    tool_name "get_journey"
    description "Timeline of one company objective, newest first: goal history (changes, links), metric readings and milestones " \
                "of the linked tasks (created, entered executing, finished, status health with note). Tasks from projects you " \
                "cannot access appear only in 'hidden' as counts per day and milestone, without titles."
    input_schema(properties: { id: { type: "integer", description: "Objective id (see list_objectives)" } }, required: [ "id" ])
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:) = RumoMcp.respond(server_context, :strategy) { |api| api.journey(id) }
  end
end
