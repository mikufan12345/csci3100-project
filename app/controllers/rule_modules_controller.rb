class RuleModulesController < ApplicationController
  before_action :authenticate_user!

  def create
    game = find_in_studio(GameProject, params[:game_project_id])
    return if game.nil?
    return unless authorize_role!(User::STUDIO_ADMIN)

    @rule_module = game.rule_modules.new(rule_module_params)

    if @rule_module.save
      redirect_to game_project_path(game), notice: "Module created."
    else
      @game_project = game
      @public_version = game.rulebook_versions.find_by(status: RulebookVersion::STATUS_PUBLIC)
      render "game_projects/show", status: :unprocessable_entity
    end
  end

  private

  def rule_module_params
    params.require(:rule_module).permit(:title)
  end
end
