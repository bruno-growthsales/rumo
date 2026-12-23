module RumoMcp
  class FindSimilar < MCP::Tool
    tool_name "find_similar"
    description "Find up to 3 tasks (cards) of a project that look like the given text, most similar first, with similarity from 0 to 1 and source: \"title\" (trigram similarity of the title, ignoring case and accents) or \"meaning\" (the same problem in other words, by embeddings of title, impact, learning and ideas; only in projects with AI on). Covers open tasks and tasks finished in the last 90 days; canceled ones are left out. Use it before creating a task to avoid duplicates (create_task and create_many also return similar when they find some, without blocking)."
    input_schema(
      properties: {
        project_id: { type: "integer" },
        text: { type: "string", description: "Title (or draft title) to compare" }
      },
      required: %w[project_id text]
    )
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context) { |api| api.find_similar(**args) }
  end
end
