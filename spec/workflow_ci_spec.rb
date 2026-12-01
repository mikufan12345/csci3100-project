# frozen_string_literal

require "rails_helper"

RSpec.describe "CI workflow" do
  let(:workflow) { Rails.root.join(".github", "workflows", "ci.yml").read }

  it "enforces RSpec, Cucumber, and the coverage gate without continue-on-error" do
    expect(workflow).to include("run: bin/rspec")
    expect(workflow).to include("run: bundle exec cucumber")
    expect(workflow).to include("run: bundle exec rake test:coverage_check")
    expect(workflow).not_to include("continue-on-error")
  end
end
