class RulebookInclusion < ApplicationRecord
  belongs_to :rulebook_version
  belongs_to :rule_module

  validate :module_and_version_same_game
  validate :version_still_accepts_modules, on: [:create, :update]
  before_destroy :keep_published_module_set

  private

  def module_and_version_same_game
    return if rule_module.nil? || rulebook_version.nil?
    return if rule_module.game_project_id == rulebook_version.game_project_id

    errors.add(:rule_module, "must belong to the version's game")
  end

  # Story 1: once a version leaves draft, its module set stays put.
  # The stored status is what counts. Assigning draft in memory must not reopen it.
  def version_still_accepts_modules
    return if rulebook_version.nil?

    if stored_status_frozen?(rulebook_version)
      errors.add(:rulebook_version, "modules are frozen once the version leaves draft")
      return
    end

    return unless persisted? && will_save_change_to_rulebook_version_id?

    previous = RulebookVersion.find_by(id: rulebook_version_id_in_database)
    return if previous.nil? || !stored_status_frozen?(previous)

    errors.add(:rulebook_version, "modules are frozen once the version leaves draft")
  end

  # A parent destroy may remove the join row with the version or the module.
  # A direct destroy must not change a published module set.
  def keep_published_module_set
    return if destroyed_by_association
    return if rulebook_version.nil?
    return unless stored_status_frozen?(rulebook_version)

    errors.add(:rulebook_version, "modules are frozen once the version leaves draft")
    throw(:abort)
  end

  def stored_status_frozen?(version)
    status = if version.persisted?
      version.class.where(id: version.id).pick(:status)
    else
      version.status
    end
    return true if version.persisted? && status.nil?

    status.to_i != RulebookVersion::STATUS_DRAFT
  end
end
