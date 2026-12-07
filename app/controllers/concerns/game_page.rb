# frozen_string_literal: true

# Shared game-page state for the show screen and for 422 re-renders.
module GamePage
  private

  def load_game_page(game)
    @game_project = game
    @public_version = game.rulebook_versions.find_by(status: RulebookVersion::STATUS_PUBLIC)
    if @public_version
      @session = current_user.playtest_sessions.where(rulebook_version: @public_version).order(:id).last
      @feedback = @session.feedbacks.build if @session
    end
    @own_feedback = Feedback.joins(playtest_session: :rulebook_version)
                           .where(playtest_sessions: { user_id: current_user.id })
                           .where(rulebook_versions: { game_project_id: game.id })
                           .order(id: :desc)
  end
end
