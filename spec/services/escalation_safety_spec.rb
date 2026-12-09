# frozen_string_literal: true

require "zlib"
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

  it "takes a transaction-scoped advisory lock for the module and severity" do
    report("carol@example.com", "Carol on combat.")
    report("frank@example.com", "Frank on combat.")

    connection = ActiveRecord::Base.connection
    locked_sql = nil
    allow(connection).to receive(:execute).and_wrap_original do |original, sql, *args|
      result = original.call(sql, *args)
      locked_sql = sql if sql.to_s.include?("pg_advisory_xact_lock")
      result
    end

    report("grace@example.com", "Grace on combat.")

    expected_key = Zlib.crc32("escalate_feedback:#{combat.id}:#{Feedback::SEVERITY_HIGH}")
    expect(locked_sql).to include("pg_advisory_xact_lock(#{expected_key})")
    expect(Escalation.where(rule_module: combat, severity: Feedback::SEVERITY_HIGH).count).to eq(1)
  end

  # These examples commit real rows so two threads on separate DB
  # connections can actually race; with transactional fixtures every thread
  # would share one serialized connection and the race could not show.
  # Each example cleans up its committed rows again.
  context "when threads race on committed rows" do
    self.use_transactional_tests = false

    # Commits one playtester + qualified session + high-severity combat
    # report. Returns the feedback row.
    def race_report!(studio, game, version, combat, email)
      user = member!(studio, User::PLAYTESTER, email)
      Feedback.create!(
        playtest_session: session!(user, version),
        rule_module: combat,
        comments: "#{email} on combat.",
        status: 0,
        severity: Feedback::SEVERITY_HIGH
      )
    end

    # Deletes every row the racing examples committed, newest tables first.
    def purge_race_rows!(studio, game)
      if game
        session_ids = PlaytestSession.where(rulebook_version_id: game.rulebook_version_ids).pluck(:id)
        Feedback.where(playtest_session_id: session_ids).delete_all
        Escalation.where(rule_module_id: game.rule_module_ids).delete_all
        PlaytestSession.where(id: session_ids).delete_all
        RulebookInclusion.where(rulebook_version_id: game.rulebook_version_ids).delete_all
        RulebookVersion.where(game_project_id: game.id).delete_all
        RuleModule.where(game_project_id: game.id).delete_all
        GameProject.delete(game.id)
      end
      return unless studio

      User.where(studio_id: studio.id).delete_all
      Studio.delete(studio.id)
    end

    # Two threads wait on the same two queues, then run their callback on
    # their own pooled connection so neither sees the other's uncommitted
    # rows before both are already moving.
    def race_two(emails, &work)
      ready = Queue.new
      go = Queue.new
      failures = Queue.new
      threads = emails.map do |email|
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            ready << true
            go.pop
            work.call(email)
          end
        rescue StandardError => e
          failures << e
        end
      end

      emails.size.times { ready.pop }
      emails.size.times { go << true }
      threads.each(&:join)
      failures
    end

    it "escalates when the 2nd and 3rd distinct playtesters race" do
      studio = nil
      game = nil
      begin
        studio = studio!("Race Escalation Co.")
        game = game!(studio)
        combat = mod!(game, "Combat")
        version = version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)
        include_module!(version, combat)
        race_report!(studio, game, version, combat, "seed-#{SecureRandom.hex(4)}@example.com")

        failures = race_two(%w[race-a@example.com race-b@example.com]) do |email|
          race_report!(studio, game, version, combat, email)
        end

        expect(failures.size.times.map { failures.pop }).to be_empty
        feedbacks = Feedback.where(rule_module: combat, severity: Feedback::SEVERITY_HIGH).to_a
        escalations = Escalation.where(rule_module: combat, severity: Feedback::SEVERITY_HIGH).to_a
        expect(feedbacks.size).to eq(3)
        expect(escalations.size).to eq(1)
        expect(feedbacks.map(&:priority)).to all(eq(Feedback::PRIORITY_ESCALATED))
        expect(feedbacks.map(&:escalation_id)).to all(eq(escalations.first.id))
      ensure
        purge_race_rows!(studio, game)
      end
    end

    it "holds the advisory lock inside a transaction when the service is called directly" do
      studio = nil
      game = nil
      begin
        studio = studio!("Race Escalation Co.")
        game = game!(studio)
        combat = mod!(game, "Combat")
        version = version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)
        include_module!(version, combat)
        feedback = race_report!(studio, game, version, combat, "solo-#{SecureRandom.hex(4)}@example.com")

        connection = ActiveRecord::Base.connection
        open_at_lock = nil
        allow(connection).to receive(:execute).and_wrap_original do |original, sql, *args|
          result = original.call(sql, *args)
          open_at_lock = connection.open_transactions if sql.to_s.include?("pg_advisory_xact_lock")
          result
        end

        expect(connection.open_transactions).to eq(0)
        EscalateFeedback.call(feedback)
        expect(open_at_lock).to be >= 1
      ensure
        purge_race_rows!(studio, game)
      end
    end

    it "keeps one escalation when the 3rd and 4th distinct playtesters race" do
      studio = nil
      game = nil
      begin
        studio = studio!("Race Escalation Co.")
        game = game!(studio)
        combat = mod!(game, "Combat")
        version = version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)
        include_module!(version, combat)
        race_report!(studio, game, version, combat, "seed-a-#{SecureRandom.hex(4)}@example.com")
        race_report!(studio, game, version, combat, "seed-b-#{SecureRandom.hex(4)}@example.com")

        failures = race_two(%w[race-c@example.com race-d@example.com]) do |email|
          race_report!(studio, game, version, combat, email)
        end

        expect(failures.size.times.map { failures.pop }).to be_empty
        feedbacks = Feedback.where(rule_module: combat, severity: Feedback::SEVERITY_HIGH).to_a
        escalations = Escalation.where(rule_module: combat, severity: Feedback::SEVERITY_HIGH).to_a
        expect(feedbacks.size).to eq(4)
        expect(escalations.size).to eq(1)
        expect(feedbacks.map(&:priority)).to all(eq(Feedback::PRIORITY_ESCALATED))
        expect(feedbacks.map(&:escalation_id)).to all(eq(escalations.first.id))
      ensure
        purge_race_rows!(studio, game)
      end
    end
  end
end
