class EscalationsController < ApplicationController
  before_action :authenticate_user!

  # The escalation report is a studio-admin view of the studio's escalations.
  # Optional ?game_project_id= narrows it to one of the studio's games.
  def index
    return unless authorize_role!(User::STUDIO_ADMIN)

    @escalations = Escalation
                   .joins(rule_module: :game_project)
                   .merge(@studio.game_projects)
                   .includes(rule_module: :game_project)
    if params[:game_project_id].present?
      game = find_in_studio(GameProject, params[:game_project_id])
      return if game.nil?

      @escalations = @escalations.where(rule_modules: { game_project_id: game.id })
    end
    @escalations = @escalations.order(:id).to_a
    @playtester_counts = playtester_counts_for(@escalations)
  end

  private

  # One grouped count for the whole report. Missing pairs have no feedback yet.
  def playtester_counts_for(escalations)
    module_ids = escalations.map(&:rule_module_id)
    return {} if module_ids.empty?

    rows = Feedback.where(rule_module_id: module_ids)
                   .joins(:playtest_session)
                   .group(:rule_module_id, :severity)
                   .distinct
                   .count(PlaytestSession.arel_table[:user_id])
    rows.each_with_object({}) do |(key, count), memo|
      module_id, severity = key
      memo[[module_id.to_i, severity.to_i]] = count
    end
  end
end
