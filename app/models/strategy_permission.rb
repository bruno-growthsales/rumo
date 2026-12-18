# Quem pode o quê nas metas da empresa. Ler: quem é membro aceito de algum projeto.
# Editar: quem tem a marca users.strategist (ligada pelo servidor: rumo:strategist[email]).
# Lançar leitura: quem edita e também o dono do objetivo da métrica.
class StrategyPermission
  attr_reader :user

  def initialize(user)
    @user = user
  end

  def can_read? = @can_read.nil? ? (@can_read = user.present? && user.memberships.exists?) : @can_read
  def can_edit? = can_read? && user.strategist?
  def can_record?(metric) = can_edit? || (can_read? && metric.objective&.owner_id == user.id)

  def to_h = { canEdit: can_edit? }
end
