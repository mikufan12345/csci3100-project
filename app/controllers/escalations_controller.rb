class EscalationsController < ApplicationController
  before_action :authenticate_user!

  # The escalation report is a studio-admin view of the studio's escalations.
  # Optional ?game_project_id= narrows it to one of the studio's games.
  def index
    return unless authorize_role!(User::STUDIO_ADMIN)

    @escalations = Escalation
                   .joins(rule_module: :game_project)
                   .merge(@studio.game_projects)
                   .includes(:rule_module)
    if params[:game_project_id].present?
      game = find_in_studio(GameProject, params[:game_project_id])
      return if game.nil?

      @escalations = @escalations.where(rule_modules: { game_project_id: game.id })
    end
    @escalations = @escalations.order(:id)
  end
end