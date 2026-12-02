# An escalation groups three or more playtesters who reported the same
# RuleModule at the same severity (Business Rule 3). One row per
# module + severity; later reporters join the existing row.
class Escalation < ApplicationRecord
  # Priority (escalations.priority and feedbacks.priority, integer)
  PRIORITY_NORMAL    = 0
  PRIORITY_ESCALATED = 1

  belongs_to :rule_module
  has_many :feedbacks, dependent: :nullify

  attribute :priority, :integer, default: PRIORITY_ESCALATED

  validates :severity, inclusion: { in: Feedback::SEVERITIES.values }
  validates :priority, inclusion: { in: [PRIORITY_NORMAL, PRIORITY_ESCALATED] }

  def severity_name
    Feedback::SEVERITIES.key(severity)
  end

  # Business Rule 3: distinct playtesters for this module and severity.
  # Archived rows are not linked, and they still count.
  def distinct_playtester_count
    Feedback.where(rule_module_id: rule_module_id, severity: severity)
            .joins(:playtest_session)
            .distinct
            .count(PlaytestSession.arel_table[:user_id])
  end
end