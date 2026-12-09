# frozen_string_literal: true

require "rails_helper"

RSpec.describe Feedback, type: :model do
  let(:studio) { studio!("Neon Dice Co.") }
  let(:playtester) { member!(studio, User::PLAYTESTER, "carol@example.com") }
  let(:game) { game!(studio) }
  let(:rule_module) { mod!(game, "Combat") }
  let(:other_module) { mod!(game, "Magic") }
  let(:version) { version!(game, number: 1, status: 1) }
  let(:qualified) { session!(playtester, version, minutes: 30, scenarios: 2) }

  # The play-gate examples use Combat. Magic stays out of the version so the
  # inclusion example still has a module to reject.
  before do
    include_module!(version, rule_module)
  end

  def build_feedback(session, comments, **attrs)
    Feedback.new({
      playtest_session: session,
      rule_module: rule_module,
      comments: comments,
      status: 0
    }.merge(attrs))
  end

  it "stores feedback at 30 minutes and 2 scenarios" do
    feedback = build_feedback(qualified, "Long enough to count.")
    expect(feedback).to be_valid
    expect { feedback.save! }.to change(Feedback, :count).by(1)
    expect(feedback.reload.comments).to eq("Long enough to count.")
    expect(feedback.status).to eq(0)
  end

  it "rejects feedback under 30 minutes and stores nothing" do
    short = session!(playtester, version, minutes: 29, scenarios: 2)
    feedback = build_feedback(short, "Too short to count.")
    expect(feedback).not_to be_valid
    expect(feedback.errors.full_messages).to include("Playtime must be at least 30 minutes.")
    expect { feedback.save }.not_to change(Feedback, :count)
  end

  it "rejects feedback with fewer than 2 scenarios and stores nothing" do
    thin = session!(playtester, version, minutes: 30, scenarios: 1)
    feedback = build_feedback(thin, "Too few scenarios.")
    expect(feedback).not_to be_valid
    expect(feedback.errors.full_messages).to include("At least 2 scenarios must be completed.")
    expect { feedback.save }.not_to change(Feedback, :count)
  end

  it "requires comments" do
    feedback = build_feedback(qualified, "")
    expect(feedback).not_to be_valid
  end

  it "requires a severity" do
    feedback = build_feedback(qualified, "Missing severity.", severity: nil)
    expect(feedback).not_to be_valid
  end

  it "rejects a module that is not in the session's version" do
    feedback = build_feedback(qualified, "Magic was not in this book.", rule_module: other_module)
    expect(feedback).not_to be_valid
  end

  it "rejects a module that is only included in another version of the same game" do
    version.update_columns(status: RulebookVersion::STATUS_ARCHIVED)
    other_version = version!(game, number: 2, status: RulebookVersion::STATUS_PUBLIC)
    include_module!(other_version, other_module)
    session = session!(playtester, other_version, minutes: 40, scenarios: 2)
    feedback = build_feedback(session, "Magic is not in the archived version.", rule_module: rule_module)
    expect(feedback).not_to be_valid
  end

  it "keeps the submitted comments when a later save posts new text" do
    feedback = build_feedback(qualified, "Keep this sentence.")
    feedback.save!
    feedback.comments = "Tampered sentence."
    feedback.status = 1
    feedback.save
    reloaded = Feedback.find(feedback.id)
    expect(reloaded.comments).to eq("Keep this sentence.")
  end

  it "refuses a status change once the version is archived" do
    feedback = build_feedback(qualified, "Keep this sentence.")
    feedback.save!
    version.update_columns(status: 2)
    feedback.status = 1
    feedback.save
    expect(feedback.reload.status).to eq(0)
  end

  it "does not let a caller set escalated priority on a lone report" do
    feedback = build_feedback(qualified, "Please escalate me.", priority: 1)
    feedback.save!
    expect(feedback.reload.priority).to eq(0)
    expect(Escalation.count).to eq(0)
  end

  it "rejects new feedback once the session's version has been archived" do
    session = session!(playtester, version, minutes: 30, scenarios: 2)
    version.update_columns(status: RulebookVersion::STATUS_ARCHIVED)
    feedback = build_feedback(session, "Late note.")
    expect(feedback).not_to be_valid
    expect(feedback.errors.full_messages.join(" ")).to include("archived rulebook version")
    expect { feedback.save }.not_to change(Feedback, :count)
  end

  it "names a draft version as a public-version problem, not an archive problem" do
    session = session!(playtester, version, minutes: 30, scenarios: 2)
    version.update_columns(status: RulebookVersion::STATUS_DRAFT)
    feedback = build_feedback(session, "Early note.")
    expect(feedback).not_to be_valid
    messages = feedback.errors.full_messages.join(" ")
    expect(messages).to include("public rulebook version")
    expect(messages).not_to include("archived rulebook version")
    expect { feedback.save }.not_to change(Feedback, :count)
  end

  it "rejects an out-of-range status" do
    feedback = build_feedback(qualified, "Bad status.", status: 99)
    expect(feedback).not_to be_valid
    expect(feedback.errors[:status]).not_to be_empty
  end

  it "rejects an out-of-range priority on update" do
    feedback = build_feedback(qualified, "Keep this sentence.")
    feedback.save!
    feedback.priority = 99
    expect(feedback).not_to be_valid
    expect(feedback.errors[:priority]).not_to be_empty
  end
end
