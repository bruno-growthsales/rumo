module RumoMcp
  class GetWeeklyDigest < MCP::Tool
    tool_name "get_weekly_digest"
    description "Weekly digest of a person, the same content of the Monday email: what they finished in the last 7 days (done), " \
                "status updates posted, tasks in progress, tasks overdue, stale or marked at risk (with reasons), and the company " \
                "goals they can see (progress, required vs current pace per week, projection). empty: true means the email would " \
                "not be sent. Without person_id, the caller's digest; another person's covers only the projects you share."
    input_schema(
      properties: {
        person_id: { type: "integer", description: "Member id (see list_projects); omit for yourself" }
      }
    )
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(server_context:, person_id: nil) = RumoMcp.respond(server_context, :team) { |api| api.weekly_digest(person_id:) }
  end
end
