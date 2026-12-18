module RumoMcp
  module Prompts
    class PlanInitiative < Base
      prompt_name "plan_initiative"
      title "Plan an initiative"
      description "Break a task into child tasks with dependencies and dates, respecting the project's lock_mode."
      arguments [
        MCP::Prompt::Argument.new(name: "card_id", description: "Task (card) id to plan", required: true),
        MCP::Prompt::Argument.new(name: "starts_on", description: "First day of the plan, YYYY-MM-DD (optional)")
      ]

      class << self
        private
          def text(args)
            card_id = id(args, "card_id") or raise invalid("card_id is required")
            start = date(args, "starts_on") || "the task's starts_on, or today"
            <<~TEXT
              Plan task ##{card_id} in Rumo: child tasks, dependencies and dates.

              1. get_task id #{card_id}: title, description, stage, dates, children, links and project. list_projects gives that project's flow, lock_mode, areas and members.
              2. Draft 3 to 10 child tasks, each one person's work for a few days, with owner (member id), area and estimate_hours. Show the draft and ask for confirmation before writing anything.
              3. Create them in one create_many call with parent_id #{card_id} (ref/parent_ref for deeper levels).
              4. Dependencies: link_tasks with kind blocks (type fs by default; ss, ff, sf and lag_days when work overlaps). No cycles.
              5. Dates: one set_dates call, starting on #{start}, so each successor starts after its predecessor per the link type. Keep the children inside the parent's due date or say clearly that the parent needs to move.
              6. Respect lock_mode: strict, a blocked task cannot start (or finish, for ff/sf) and stages are not skipped, so order the dates accordingly; warn, any skip needs a reason given by the person; free, links only flag.

              Finish with a table (task, owner, start, due, depends on) and the critical path: the longest chain of blocking links, with its finish date against the parent's due date.
              Reply in the language the person uses.
            TEXT
          end
      end
    end
  end
end
