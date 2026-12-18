module RumoMcp
  class MoveTask < MCP::Tool
    tool_name "move_task"
    description "Move a task to another stage (0-4 or key). Depends on the project's lock_mode: strict goes forward one stage at a time while requirements allow and reports what is missing when it stops; warn jumps straight to the stage but needs a reason when requirements are skipped (recorded in the history); free jumps straight without a reason. Moving back is always direct. In projects with require_root_cause, a problem only leaves the idea stage with a root cause (add_why, set_root_cause)."
    input_schema(
      properties: {
        id: { type: "integer" },
        stage: { type: "string", description: "0-4 or idea, planning, executing, measuring, finished" },
        reason: { type: "string", description: "Why requirements are being skipped (needed in lock_mode warn)" }
      },
      required: %w[id stage]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, stage:, server_context:, reason: nil) = RumoMcp.respond(server_context) { |api| api.move_task(id:, stage:, reason:) }
  end
end
