# frozen_string_literal

require "rails_helper"
$LOAD_PATH.unshift(Rails.root.join("lib").to_s)
require "coverage_gate"

RSpec.describe CoverageGate do
  def write_resultset(coverage_by_suite, line_count: 10)
    path = Rails.root.join("tmp", "coverage_gate_#{SecureRandom.hex(6)}.json")
    resultset = coverage_by_suite.to_h do |suite, covered_lines|
      covered = Array.new(line_count, 0)
      Array(covered_lines).each { |index| covered[index] = 1 }
      [suite, { "coverage" => { Rails.root.join("app", "models", "user.rb").to_s => { "lines" => covered } } }]
    end
    path.write(JSON.generate(resultset))
    path
  end

  after { Dir[Rails.root.join("tmp", "coverage_gate_*.json")].each { |path| File.delete(path) } }

  it "passes at exactly the 80% threshold" do
    covered = { "RSpec" => (0...8).to_a, "Cucumber Features" => [] }
    path = write_resultset(covered)
    result = described_class.new(resultset_path: path, required_suites: %w[RSpec Cucumber\ Features]).call
    expect(result).to be_passed
    expect(result.percent).to eq(80.0)
    expect(result.message).to include("80.00%")
  end

  it "fails below the 80% threshold" do
    covered = { "RSpec" => (0...7_999).to_a }
    path = write_resultset(covered, line_count: 10_000)
    result = described_class.new(resultset_path: path, required_suites: []).call
    expect(result).not_to be_passed
    expect(result.percent).to be < 80.0
    expect(result.message).to include("below the 80% target")
  end

  it "fails when a required suite result is missing" do
    covered = { "RSpec" => [0, 1, 2, 3, 4, 5, 6, 7, 8, 9] }
    path = write_resultset(covered)
    result = described_class.new(resultset_path: path, required_suites: %w[RSpec Cucumber\ Features]).call
    expect(result).not_to be_passed
    expect(result.message).to include("Cucumber Features")
  end

  it "fails closed when there are no relevant app lines" do
    covered = { "RSpec" => [] }
    path = write_resultset(covered, line_count: 0)
    result = described_class.new(resultset_path: path, required_suites: []).call
    expect(result).not_to be_passed
    expect(result.message).to include("no app/ lines")
  end

  it "unions coverage across suites" do
    covered = { "RSpec" => [0, 1], "Cucumber Features" => [0, 2] }
    path = write_resultset(covered, line_count: 4)
    result = described_class.new(resultset_path: path, required_suites: []).call
    expect(result.covered).to eq(3)
    expect(result.total).to eq(4)
    expect(result.percent).to eq(75.0)
  end
end
