module RumoMcp
  class LinkTasks < MCP::Tool
    tool_name "link_tasks"
    description "Link two tasks. kind blocks: from_id is the predecessor and to_id the successor; type fs (default, to starts after from finishes), ss (starts after from starts), ff (finishes after from finishes) or sf (finishes after from starts); lag_days shifts the dates (negative = lead). relates and duplicates only connect. Tasks may be in different projects you can edit. Blocking links cannot form cycles and a pair of tasks has at most one link. In lock_mode strict a blocked task cannot start (or finish, for ff/sf); in warn moving it asks for a reason; in free it is only flagged."
    input_schema(
      properties: {
        from_id: { type: "integer" },
        to_id: { type: "integer" },
        kind: { type: "string", enum: CardLink::KINDS },
        type: { type: "string", enum: CardLink::DEPENDENCIES },
        lag_days: { type: "integer" }
      },
      required: %w[from_id to_id]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(from_id:, to_id:, server_context:, kind: "blocks", type: nil, lag_days: 0)
      RumoMcp.respond(server_context) { |api| api.link_tasks(from_id:, to_id:, kind:, type:, lag_days:) }
    end
  end
end
