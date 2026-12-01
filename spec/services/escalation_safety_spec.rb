# frozen_string_literal: true

require "rails_helper"

RSpec.describe "escalation write safety" do
  let(:studio) { studio!("Neon Dice Co.") }
  let(:game) { game!(studio) }
  let(:combat) { mod!(game, "Combat") }
  let(:version) { version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC) }

  def report(email, comments)
    playtester = member!(studio, User::PLAYTESTER, email)
    feedback!(session!(playtester, version), combat, comments: comments, severity: Feedback::SEVERITY_HIGH)
  end

  it "rolls back escalation state when the triggering feedback is rolled back" do
    report("carol@example.com", "Carol on combat.")
    report("frank@example.com", "Frank on combat.")

    expect do
      ActiveRecord::Base.transaction do
        report("grace@example.com", "Grace on combat.")
        raise ActiveRecord::Rollback
      end
    end.not_to change(Escalation, :count)

    expect(Escalation.count).to be_zero
    ["Carol on combat.", "Frank on combat."].each do |comments|
      row = Feedback.find_by!(comments: comments)
      expect(row.priority).to eq(Feedback::PRIORITY_NORMAL)
      expect(row.escalation_id).to be_nil
    end
  end

  it "creates one escalation when two qualifying feedbacks race" do
    report("carol@example.com", "Carol on combat.")
    report("frank@example.com", "Frank on combat.")

    ready = Queue.new
    go = Queue.new
    failures = Queue.new
    threads = %w[grace@example.com helen@example.com].map do |email|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          ready << true
          go.pop
          report(email, "#{email} on combat.")
        end
      rescue StandardError => e
        failures << e
      end
    end

    2.times { ready.pop }
    go << true
    go << true
    threads.each(&:join)

    expect(failures).to be_empty
    expect(Escalation.where(rule_module: combat, severity: Feedback::SEVERITY_HIGH).count).to eq(1)
  end
end
