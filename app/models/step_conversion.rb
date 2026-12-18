# Une passos, soluções em uso e subtarefas numa lista só (cards filhos).
# Usada uma vez pela migração 20261218210000; fica aqui para ser testada.
# Sai junto com o modelo Step, num PR futuro.
#
# - Passo do card vira filho do card.
# - Solução em uso (não removida) vira subtarefa do card, ligada à ideia de origem
#   (cards.solution_id, que leva a nota ICE); os passos dela viram filhos dessa subtarefa.
# - Passo de ideia não usada (ou removida) não vira card: entra como lista no
#   "critério de pronto" da ideia, para seguir com ela se um dia for usada.
# Título, responsável (o primeiro que é membro), datas e ordem vão junto; passo feito vira
# subtarefa finalizada. Cada card criado ganha no histórico, além do "created", o registro
# neutro step.converted (de: id do passo; para: título). Nada no histórico é editado.
class StepConversion
  def self.run! = new.run!

  def run!
    Current.set(session: nil, api_token: nil, via: nil) do
      Card.suppressing_inertia_broadcasts do
        ActivityLog.suppressing_inertia_broadcasts do
          Project.find_each { |p| Project.transaction { convert_project(p) } }
        end
      end
    end
  end

  private
    def convert_project(project)
      @members = project.memberships.pluck(:user_id)
      project.cards.order(:id).each { |card| convert_card(card) }
    end

    def convert_card(card)
      Step.where(card_id: card.id).order(:position, :id).each { |st| convert_step(st, card) }
      Solution.where(card_id: card.id).order(:position, :id).each do |sol|
        if sol.in_use && !sol.discarded?
          # Já convertida (rodou antes): só os passos que restarem.
          sub = Card.find_by(solution_id: sol.id) || solution_subtask(sol, card)
          Step.where(solution_id: sol.id).order(:position, :id).each { |st| convert_step(st, sub) }
        else
          fold_steps(sol, card)
        end
      end
    end

    def solution_subtask(sol, card)
      sub = child(card, title: sol.title, people: sol.assignees.order("assignments.id").to_a, starts_on: sol.starts_on, due_date: sol.due_on, done: sol.done, solution_id: sol.id)
      sub.log!(kind: "acao", what: "solution.converted", from: sol.id, to: sol.title, solution: sol)
      sub
    end

    def convert_step(step, parent)
      sub = child(parent, title: step.title, people: step.assignees.order("assignments.id").to_a, starts_on: step.starts_on, due_date: step.due_on, done: step.done)
      sub.log!(kind: "acao", what: "step.converted", from: step.id, to: step.title)
      step.destroy!
      sub
    end

    # Ideia não usada: os passos viram linhas do critério de pronto ("[x]" quando feitos).
    def fold_steps(sol, card)
      steps = Step.where(solution_id: sol.id).order(:position, :id).to_a
      return if steps.empty?
      lines = steps.map { |st| "#{st.done ? '[x]' : '[ ]'} #{st.title}" }
      sol.update_columns(ready_criteria: [ sol.ready_criteria.presence, *lines ].compact.join("\n"), updated_at: Time.current)
      steps.each do |st|
        card.log!(kind: "acao", what: "step.folded", from: st.id, to: st.title, solution: sol)
        st.destroy!
      end
    end

    # Responsável: o primeiro que é membro; os outros ficam registrados no histórico do filho.
    def child(parent, title:, people:, starts_on:, due_date:, done:, solution_id: nil)
      members = people.select { @members.include?(it.id) }
      starts_on = nil if starts_on && due_date && due_date < starts_on
      sub = parent.project.create_card!({ title:, parent_id: parent.id, owner_id: members.first&.id, starts_on:, due_date:, solution_id: }.compact, creator: nil)
      sub.log!(kind: "pessoa", what: "step.assignees", to: people.map(&:name).sort.join(", ")) if people.size > 1
      sub.check!(true) if done
      sub
    end
end
