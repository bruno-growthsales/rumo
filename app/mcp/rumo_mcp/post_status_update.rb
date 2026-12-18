module RumoMcp
  class PostStatusUpdate < MCP::Tool
    tool_name "post_status_update"
    description "Post a short status update on a task: health (on_track, at_risk, off_track) and an optional note (up to 280 characters). " \
                "It is shown on the card, answers pending status requests and goes to the history. Needs permission to edit the task."
    input_schema(
      properties: {
        task_id: { type: "integer" },
        health: { type: "string", enum: StatusUpdate::HEALTHS },
        note: { type: "string", maxLength: StatusUpdate::NOTE_MAX }
      },
      required: %w[task_id health]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context, :team) { |api| api.post_status_update(**args) }
  end
end
