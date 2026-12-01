class RulebookInclusion < ApplicationRecord
  belongs_to :rulebook_version
  belongs_to :rule_module

  validate :module_and_version_same_game

  private

  def module_and_version_same_game
    return if rule_module.nil? || rulebook_version.nil?
    return if rule_module.game_project_id == rulebook_version.game_project_id

    errors.add(:rule_module, "must belong to the version's game")
  end
end
