module RumoMcp
  class GetTeamStatus < MCP::Tool
    tool_name "team_status"
    description "Team follow-up for a project. Without person_id: per member, the tasks in progress (executing stage), overdue, stale " \
                "(no activity for the project's stale_after_days), latest status health and load (open tasks). With person_id: that " \
                "person's summary for the period (done, status updates posted, in progress, at risk with reasons)."
    input_schema(
      properties: {
        project_id: { type: "integer" },
        person_id: { type: "integer", description: "Member id (see list_projects); omit for the whole team" },
        period: { type: "string", enum: ::TeamStatus::PERIODS.keys, description: "Summary window for person_id: yesterday or week (default)" },
        area_id: { type: "integer", description: "Only tasks of this area" }
      },
      required: %w[project_id]
    )
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context, :team) { |api| api.team_status(**args) }
  end
end
