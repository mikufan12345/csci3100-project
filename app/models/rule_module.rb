# A RuleModule is a named section/chapter of a game's rulebook (e.g. "Combat",
# "Magic") — the unit players give feedback about and designers revise or
# deprecate when publishing a new RulebookVersion. 
class RuleModule < ApplicationRecord
  belongs_to :game_project
  belongs_to :replaced_by, class_name: "RuleModule", optional: true
  has_many :rulebook_inclusions, dependent: :destroy
  has_many :feedbacks, dependent: :destroy
  has_many :escalations, dependent: :destroy

  validates :title, presence: true
  validate :replacement_belongs_to_same_game

  private

  def replacement_belongs_to_same_game
    return if replaced_by.nil?
    return if replaced_by.id != id && replaced_by.game_project_id == game_project_id

    errors.add(:replaced_by, "must be another module of this game")
  end
end
