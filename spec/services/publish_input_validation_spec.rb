# frozen_string_literal: true

require "rails_helper"

RSpec.describe "publish input validation" do
  let(:studio) { studio!("Neon Dice Co.") }
  let(:game) { game!(studio) }
  let(:combat) { mod!(game, "Combat") }
  let(:magic) { mod!(game, "Magic") }
  let(:current) { version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC) }
  let(:draft) { version!(game, number: 2, status: RulebookVersion::STATUS_DRAFT) }

  def publish(deprecate_module_ids: [], replacements: {})
    PublishRulebookVersion.new(
      version: draft,
      deprecate_module_ids: deprecate_module_ids,
      replacements: replacements
    ).call
  end

  def assert_rejected_publish
    note = feedback!(session!(member!(studio, User::PLAYTESTER, "carol@example.com"), current),
                     combat, comments: "Still unreviewed.", status: Feedback::STATUS_UNREVIEWED)

    expect(yield).to be(false)
    expect(draft.errors.full_messages.join(" ")).to match(/integer|module|replacement/i)
    expect(combat.reload.deprecated).to be(false)
    expect(combat.reload.replaced_by_id).to be_nil
    expect(note.reload.status).to eq(Feedback::STATUS_UNREVIEWED)
    expect(current.reload.status).to eq(RulebookVersion::STATUS_PUBLIC)
    expect(draft.reload.status).to eq(RulebookVersion::STATUS_DRAFT)
  end

  ["abc", nil, 0, -1, 999_999].each do |bad_id|
    it "rejects deprecation id #{bad_id.inspect}" do
      assert_rejected_publish { publish(deprecate_module_ids: [bad_id]) }
    end
  end

  it "rejects a deprecation id from another game" do
    foreign = mod!(game!(studio!("Dragon's Lair Designs"), "Lorebreakers"), "Heist")
    assert_rejected_publish { publish(deprecate_module_ids: [foreign.id]) }
  end

  it "rejects a mixed valid and invalid deprecation" do
    assert_rejected_publish { publish(deprecate_module_ids: [combat.id, "abc"]) }
  end

  it "accepts duplicate valid deprecations" do
    current
    expect(publish(deprecate_module_ids: [combat.id, combat.id.to_s])).to be(true)
    expect(combat.reload.deprecated).to be(true)
  end

  it "rejects a non-numeric replacement key" do
    assert_rejected_publish { publish(replacements: { "0abc" => magic.id }) }
  end

  it "rejects a non-numeric replacement value" do
    assert_rejected_publish { publish(replacements: { combat.id.to_s => "abc" }) }
  end

  it "rejects a replacement id of zero" do
    assert_rejected_publish { publish(replacements: { combat.id.to_s => 0 }) }
  end
end
