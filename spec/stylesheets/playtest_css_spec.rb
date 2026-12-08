# frozen_string_literal

require "rails_helper"

# Regression guards for the review fixes on playtest.css. The stylesheet is
# plain CSS, so the checks read the file and assert the rules that keep the
# feedback meta grid and the error boxes rendering correctly.
RSpec.describe "app/assets/stylesheets/playtest.css" do
  let(:css) { Rails.root.join("app/assets/stylesheets/playtest.css").read }
  let(:mobile) { css[/@media \(max-width: 720px\)\s*\{(.*)\}\s*$/m, 1].to_s }

  it "flattens the feedback meta wrappers on desktop so dt/dd pairs use the grid" do
    expect(css).to match(/\.meta > div\s*\{\s*display: contents;/)
  end

  it "restores block display for the meta wrappers on small screens" do
    expect(mobile).to match(/\.meta > div\s*\{\s*display: block;/)
  end

  it "keeps a bottom margin on standalone error boxes" do
    expect(css).to match(/\.errors,\s*\n\s*\.flash-alert,\s*\n\s*#error_explanation\s*\{[^}]*margin: 0 0 1rem;/)
    expect(css).not_to match(/\.errors,\s*\n\s*#error_explanation ul\s*\{[^}]*margin/)
    expect(css).to match(/\.errors\s*\{\s*padding-left: 1\.1rem;/)
    expect(css).to match(/#error_explanation ul\s*\{\s*margin: 0\.25rem 0 0;/)
  end
end