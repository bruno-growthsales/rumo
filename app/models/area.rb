class Area < ApplicationRecord
  belongs_to :project
  has_many :memberships, dependent: :nullify

  normalizes :name, with: ->(n) { n.squish }
  validates :name, presence: true, uniqueness: { scope: :project_id }

  def usage_count
    Card.where(project_id: project_id).where("area_id = :id OR exec_area_id = :id", id: id).count + memberships.count
  end
end
