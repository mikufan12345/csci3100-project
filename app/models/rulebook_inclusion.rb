class RulebookInclusion < ApplicationRecord
  belongs_to :rulebook_version
  belongs_to :rule_module

  validate :module_and_version_same_game
  validate :version_still_accepts_modules, on: :create

  private

  def module_and_version_same_game
    return if rule_module.nil? || rulebook_version.nil?
    return if rule_module.game_project_id == rulebook_version.game_project_id

    errors.add(:rule_module, "must belong to the version's game")
  end

  # Story 1: once a version leaves draft, its module set stays put.
  def version_still_accepts_modules
    return if rulebook_version.nil?
    return if rulebook_version.status == RulebookVersion::STATUS_DRAFT

    errors.add(:rulebook_version, "modules are frozen once the version leaves draft")
  end
end
