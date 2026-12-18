module RumoMcp
  module Prompts
    class WeeklyReview < Base
      MODES = %w[interactive unattended].freeze

      prompt_name "weekly_review"
      title "Weekly review"
      description "Goal vs pace, stalled and blocked work, critical path and suggested comments for one project or all of them."
      arguments [
        MCP::Prompt::Argument.new(name: "project_id", description: "Project id; empty or \"all\" for every project"),
        MCP::Prompt::Argument.new(name: "mode", description: "interactive (default: asks before posting comments) or unattended (scheduled routine: never posts comments)")
      ]

      class << self
        private
          def text(args)
            project_id = value(args, "project_id") == "all" ? nil : id(args, "project_id")
            unattended = choice(args, "mode", MODES) == "unattended"
            scope = project_id ? "project ##{project_id}" : "all of my projects"
            ids = project_id ? "[#{project_id}]" : "[] (all projects)"
            <<~TEXT
              Weekly review of #{scope} in Rumo, as of #{Date.current.iso8601}. Read first; write nothing without the rule in step 7.

              1. Goals: list_objectives, then get_objective for the objectives tied to #{project_id ? 'this project' : 'these projects'}: per main metric, required vs current pace and projected arrival against the due date; levers without initiatives.
              2. Health: analyze with project_ids #{ids}: late, blocked, stale, unassigned, ready to advance.
              3. People: team_status for #{project_id ? "project_id #{project_id}" : 'each project from list_projects'}: in progress, overdue, stale, latest health per person.
              4. Flow: get_time_report with project_ids #{ids} and from #{7.days.ago.to_date.iso8601}: bottleneck stage, lead and cycle time, stale tasks.
              5. Critical path: for blocked tasks, get_task shows blocked_by and the earliest dates the dependencies allow; point out the chains that push a due date.
              6. Report: goal vs pace (on track, at risk or off track, with numbers), what stalled, what is blocked and by what, the critical path, and 3 to 5 actions with owners.
              7. Comments: draft add_comment messages for the tasks that need a nudge, mentioning the responsible people as @Full Name (names from list_projects). #{unattended ? 'This is an unattended routine: do not post any comment; end the report with the drafts so a person can post them.' : 'Show all drafts and post only the ones the person confirms.'}
              Reply in the language the person uses.
            TEXT
          end
      end
    end
  end
end
