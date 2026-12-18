module RumoMcp
  class UndoBatch < MCP::Tool
    tool_name "undo_batch"
    description "Undo a batch: removes the items of batch_id that are still proposed (accepted ones stay)."
    input_schema(properties: { batch_id: { type: "string" } }, required: [ "batch_id" ])
    annotations(read_only_hint: false, destructive_hint: true, idempotent_hint: true, open_world_hint: false)

    def self.call(batch_id:, server_context:) = RumoMcp.respond(server_context, :strategy) { |api| api.undo_batch(batch_id:) }
  end
end
