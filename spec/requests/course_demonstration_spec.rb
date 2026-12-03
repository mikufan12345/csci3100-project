# frozen_string_literal: true

require "rails_helper"

RSpec.describe "course demonstration label", type: :request do
  it "labels the public landing page and lists no games" do
    studio!("Dragon's Lair Designs")
    game!(Studio.find_by!(name: "Dragon's Lair Designs"), "Lorebreakers")

    get root_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Course demonstration")
    expect(response.body).not_to include("Lorebreakers")
  end
end
