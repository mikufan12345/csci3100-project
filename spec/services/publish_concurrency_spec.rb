# frozen_string_literal: true

require "rails_helper"

RSpec.describe "publish concurrency", use_transactional_fixtures: false do
  let(:studio) { studio!("Neon Dice Co.") }
  let(:game) { game!(studio) }
  let(:combat) { mod!(game, "Combat") }
  let(:carol) { member!(studio, User::PLAYTESTER, "carol@example.com") }

  after do
    ActiveRecord::Base.connection.commit_db_transaction unless ActiveRecord::Base.connection.transaction_open?
    Feedback.delete_all
    PlaytestSession.delete_all
    RulebookInclusion.delete_all
    RulebookVersion.delete_all
    RuleModule.delete_all
    GameProject.delete_all
    User.delete_all
    Studio.delete_all
    ActiveRecord::Base.connection.begin_db_transaction
  end

  def publish(version)
    PublishRulebookVersion.new(version: version, deprecate_module_ids: [], replacements: {}).call
  end

  it "refuses a stale in-memory draft after another object publishes it" do
    current = version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)
    draft = version!(game, number: 2, status: RulebookVersion::STATUS_DRAFT)
    stale = RulebookVersion.find(draft.id)
    note = feedback!(session!(carol, current), combat, comments: "Combat is slow.", status: 0)

    expect(publish(draft)).to be(true)
    service = PublishRulebookVersion.new(version: stale, deprecate_module_ids: [], replacements: {})
    expect(service.call).to be(false)
    expect(service.failure_message).to include("only a draft version can be published")
    expect(draft.reload.status).to eq(RulebookVersion::STATUS_PUBLIC)
    expect(note.reload.status).to eq(Feedback::STATUS_UNREVIEWED)
  end

  it "leaves no BR2 stamps or archive when the publish cannot complete" do
    current = version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)
    draft = version!(game, number: 2, status: RulebookVersion::STATUS_DRAFT)
    note = feedback!(session!(carol, current), combat, comments: "Combat is slow.", status: 0)

    allow_any_instance_of(RulebookVersion).to receive(:update).and_return(false)
    result = PublishRulebookVersion.new(
      version: draft,
      deprecate_module_ids: [combat.id],
      replacements: {}
    ).call

    expect(result).to be(false)
    expect(note.reload.status).to eq(Feedback::STATUS_UNREVIEWED)
    expect(current.reload.status).to eq(RulebookVersion::STATUS_PUBLIC)
    expect(draft.reload.status).to eq(RulebookVersion::STATUS_DRAFT)
    expect(combat.reload.deprecated).to be(false)
  end

  it "takes a per-game transaction-scoped advisory lock inside the publish transaction" do
    version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)
    draft = version!(game, number: 2, status: RulebookVersion::STATUS_DRAFT)
    lock_key = (game.id << 32) | 0x5055424c
    connection = ActiveRecord::Base.connection
    acquired_during_publish = nil

    allow(connection).to receive(:select_value).and_wrap_original do |original, sql, *args|
      result = original.call(sql, *args)
      acquired_during_publish = result if sql.include?("pg_try_advisory_xact_lock") && result == true
      result
    end

    expect(publish(draft)).to be(true)
    expect(acquired_during_publish).to be(true)
  end
end
