# frozen_string_literal: true

require "rails_helper"

RSpec.describe "shared navigation", type: :request do
  let(:studio) { studio!("Neon Dice Co.") }
  let(:admin) { member!(studio, User::STUDIO_ADMIN, "admin@example.com") }
  let(:arbiter) { member!(studio, User::ARBITER, "arbiter@example.com") }
  let(:playtester) { member!(studio, User::PLAYTESTER, "tester@example.com") }

  it "links back to the games home page for a playtester" do
    sign_in playtester
    get root_path

    expect(response.body).to include(%(href="#{root_path}"))
    expect(response.body).to match(/<a[^>]*href="#{Regexp.escape(root_path)}"[^>]*>Games<\/a>/)
  end

  it "links back to the games home page for an arbiter" do
    sign_in arbiter
    get feedbacks_path

    expect(response.body).to match(/<a[^>]*href="#{Regexp.escape(root_path)}"[^>]*>Games<\/a>/)
  end

  it "links back to the games home page for an admin" do
    sign_in admin
    get escalations_path

    expect(response.body).to match(/<a[^>]*href="#{Regexp.escape(root_path)}"[^>]*>Games<\/a>/)
  end

  it "does not show the signed-in home tab to a signed-out visitor" do
    get new_user_session_path

    expect(response.body).not_to match(/<a[^>]*href="#{Regexp.escape(root_path)}"[^>]*>Games<\/a>/)
  end
end
