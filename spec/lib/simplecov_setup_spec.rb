# frozen_string_literal

require "rails_helper"

RSpec.describe "shared SimpleCov setup" do
  let(:setup) { Rails.root.join("lib", "simplecov_setup.rb").read }

  it "uses SimpleCov.skip rather than the deprecated add_filter" do
    expect(setup).to include("SimpleCov.skip")
    expect(setup).not_to include("add_filter")
  end

  it "is required by RSpec, Cucumber, and Minitest before Rails loads" do
    expect(Rails.root.join("spec", "rails_helper.rb").read).to include('require_relative "../lib/simplecov_setup"')
    expect(Rails.root.join("features", "environment.rb").read).to include('require_relative "../lib/simplecov_setup"')
    expect(Rails.root.join("test", "test_helper.rb").read).to include('require_relative "../lib/simplecov_setup"')
  end

  it "can skip coverage explicitly for dry runs" do
    expect(setup).to include('ENV["COVERAGE"]')
    expect(setup).to include("SimpleCov.skip")
  end
end
