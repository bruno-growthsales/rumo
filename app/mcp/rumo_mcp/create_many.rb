module RumoMcp
  class CreateMany < MCP::Tool
    tool_name "create_many"
    description "Create several tasks in one transaction (all or nothing), e.g. a plan broken into child tasks. Each item takes the same fields as create_task plus ref, a local name, and parent_ref, the ref of an earlier item of the same batch that becomes its parent. Returns the created ids by ref; an item that looks like an existing task (outside the batch; by title, or by meaning in projects with AI on) also gets similar, up to 3 of them (id, title, stage, source). Nothing is blocked."
    input_schema(
      properties: {
        tasks: {
          type: "array", maxItems: TaskApi::MANY_LIMIT,
          items: {
            type: "object",
            properties: {
              ref: { type: "string", description: "Local name to reference this task from later items" },
              parent_ref: { type: "string", description: "ref of an earlier item that is the parent" },
              parent_id: { type: "integer", description: "An existing task that is the parent" },
              project_id: { type: "integer", description: "Required unless the item has a parent" },
              title: { type: "string" },
              description: { type: "string" },
              area_id: { type: "integer" },
              owner_id: { type: "integer" },
              starts_on: { type: "string", format: "date" },
              due_date: { type: "string", format: "date" },
              first_subtask: { type: "string" },
              stage: { type: %w[string integer] },
              ice_enabled: { type: "boolean" }
            },
            required: [ "title" ]
          }
        }
      },
      required: [ "tasks" ]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(tasks:, server_context:) = RumoMcp.respond(server_context) { |api| api.create_many(tasks:) }
  end
end
