# Publishes one draft and archives the previous public version of that game.
#
# Inside one transaction, in this order (Business Rule 2):
#   1. lock the game row and the game's versions, then re-read the draft,
#   2. deprecate the named modules and record their replacements,
#   3. stamp eligible feedback on OLDER versions as re_evaluation,
#   4. archive the previous public version,
#   5. make the draft public,
#   6. commit everything or roll it all back.
#
# The stamp runs while the older version is still public, which is why it is
# never blocked by the archived read-only freeze.
class PublishRulebookVersion
  attr_reader :failure_message

  def initialize(version:, deprecate_module_ids:, replacements:, lock: true)
    @version = version
    @lock_game = lock
    @deprecate_module_ids = parse_ids(Array(deprecate_module_ids))
    @replacements = normalize_replacements(replacements || {})
  end

  def call
    succeeded = false

    if @deprecate_module_ids.nil? || @replacements.nil?
      return reject("module ids must be positive integers")
    end
    unless valid_replacements?
      return reject("a replacement must name another module of this game")
    end
    unless valid_deprecations?
      return reject("a deprecated module must belong to this game")
    end

    RulebookVersion.transaction do
      if @lock_game && !lock_game!(@version.game_project_id)
        @failure_message = "another version was published concurrently"
        raise ActiveRecord::Rollback
      end

      game = GameProject.find(@version.game_project_id)
      game.association(:rulebook_versions).reset
      versions = game.rulebook_versions.lock.load
      fresh_version = versions.detect { |row| row.id == @version.id }

      unless fresh_version&.status == RulebookVersion::STATUS_DRAFT
        @version = fresh_version || @version
        @failure_message = "only a draft version can be published"
        raise ActiveRecord::Rollback
      end

      @version = fresh_version
      affected_module_ids = @deprecate_module_ids + @replacements.keys

      deprecate_modules(game, affected_module_ids)
      stamp_re_evaluation(game, affected_module_ids)

      game.rulebook_versions.where(status: RulebookVersion::STATUS_PUBLIC)
                            .where.not(id: @version.id)
                            .update_all(status: RulebookVersion::STATUS_ARCHIVED)
      game.association(:rulebook_versions).reset

      unless @version.update(status: RulebookVersion::STATUS_PUBLIC)
        @failure_message = @version.errors.full_messages.join(", ")
        raise ActiveRecord::Rollback
      end

      succeeded = true
    end

    succeeded
  rescue ActiveRecord::RecordNotUnique
    reject("another version was published concurrently")
  end

  private

  def reject(message)
    @failure_message = message
    @version.errors.add(:base, message)
    false
  end

  # Advisory locks serialize publishes per game across every process, not
  # just threads sharing one Rails connection pool. Released by the
  # surrounding transaction on commit or rollback.
  def lock_game!(game_id)
    ActiveRecord::Base.connection.select_value("SELECT pg_try_advisory_xact_lock(#{Integer(game_id)})")
  end

  def parse_ids(values)
    ids = values.map { |value| parse_id(value) }
    return if ids.any?(&:nil?)

    ids.uniq
  end

  def parse_id(value)
    id = Integer(value.to_s, 10, exception: false)
    id if id && id.positive?
  end

  def normalize_replacements(raw)
    raw.to_h do |old_id, new_id|
      old = parse_id(old_id)
      new = parse_id(new_id)
      return nil if old.nil? || new.nil?

      [old, new]
    end
  rescue NoMethodError, TypeError
    nil
  end

  # A replacement maps a module of this game to a DIFFERENT module of the
  # same game. Anything else (foreign id, missing id, self) refuses the
  # whole publish: `update_all` would otherwise write any integer past the
  # model's validations.
  def valid_replacements?
    game = @version.game_project
    @replacements.all? do |old_id, new_id|
      old = game.rule_modules.find_by(id: old_id)
      new = game.rule_modules.find_by(id: new_id)
      !old.nil? && !new.nil? && old.id != new.id
    end
  end

  def valid_deprecations?
    game = @version.game_project
    game.rule_modules.where(id: @deprecate_module_ids).count == @deprecate_module_ids.size
  end

  def deprecate_modules(game, module_ids)
    return if module_ids.empty?

    game.rule_modules.where(id: module_ids)
                    .where(deprecated: false)
                    .update_all(deprecated: true)

    @replacements.each do |old_id, new_id|
      game.rule_modules.where(id: old_id)
                      .update_all(replaced_by_id: new_id)
    end
  end

  # Business Rule 2: feedback on the affected modules in versions older than
  # the one being published is stamped re_evaluation when it is still
  # unreviewed or a valid bug. Terminal verdicts, an existing stamp, and
  # everything the row carries (comments, severity, priority) stay put.
  def stamp_re_evaluation(game, module_ids)
    return if module_ids.empty?

    eligible = Feedback
              .joins(:rule_module, playtest_session: :rulebook_version)
              .where(rule_modules: { id: module_ids, game_project_id: game.id })
              .where(rulebook_versions: { version_number: 0...@version.version_number })
              .where(status: [Feedback::STATUS_UNREVIEWED, Feedback::STATUS_VALID_BUG])

    eligible.find_each do |row|
      row.update_column(:status, Feedback::STATUS_RE_EVALUATION)
    end
  end
end
