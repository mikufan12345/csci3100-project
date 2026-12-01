# frozen_string_literal: true

require "rails_helper"

RSpec.describe "publish concurrency", use_transactional_fixtures: false do
  let(:studio) { studio!("Neon Dice Co.") }
  let(:game) { game!(studio) }
  let(:combat) { mod!(game, "Combat") }
  let(:carol) { member!(studio, User::PLAYTESTER, "carol@example.com") }

  after do
    Feedback.delete_all
    PlaytestSession.delete_all
    RulebookInclusion.delete_all
    RulebookVersion.delete_all
    RuleModule.delete_all
    GameProject.delete_all
    User.delete_all
    Studio.delete_all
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
    expect(publish(stale)).to be(false)
    expect(stale.errors.full_messages.join(" ")).to include("only a draft version can be published")
    expect(draft.reload.status).to eq(RulebookVersion::STATUS_PUBLIC)
    expect(note.reload.status).to eq(Feedback::STATUS_UNREVIEWED)
  end

  it "leaves no BR2 stamps or archive when the publish cannot complete" do
    current = version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)
    draft = version!(game, number: 2, status: RulebookVersion::STATUS_DRAFT)
    note = feedback!(session!(carol, current), combat, comments: "Combat is slow.", status: 0)

    allow(draft).to receive(:update).and_return(false)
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

  it "serializes two drafts of the same game to one public version" do
    version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)
    draft_two = version!(game, number: 2, status: RulebookVersion::STATUS_DRAFT)
    draft_three = version!(game, number: 3, status: RulebookVersion::STATUS_DRAFT)

    ready = Queue.new
    go = Queue.new
    results = Queue.new
    failures = Queue.new

    threads = [draft_two.id, draft_three.id].map do |id|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          version = RulebookVersion.find(id)
          ready << true
          go.pop
          results << publish(version)
        end
      rescue StandardError => e
        failures << e
      end
    end

    2.times { ready.pop }
    2.times { go << true }
    threads.each(&:join)

    expect(failures).to be_empty
    expect(results.size).to eq(2)
    expect(results.pop).to be_in([true, false])
    expect(game.rulebook_versions.where(status: RulebookVersion::STATUS_PUBLIC).count).to eq(1)
    expect(game.rulebook_versions.where(status: RulebookVersion::STATUS_DRAFT).count).to eq(1)
  end
end
