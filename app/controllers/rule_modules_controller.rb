class RuleModulesController < ApplicationController
  before_action :authenticate_user!

  def create
    game = find_in_studio(GameProject, params[:game_project_id])
    return if game.nil?
    return unless authorize_role!(User::STUDIO_ADMIN)

    @module = game.rule_modules.new(module_params)
    if @module.save
      redirect_to game_project_path(game)
    else
      @game_project = game
      prepare_game_page(game)
      render "game_projects/show", status: :unprocessable_entity
    end
  end

  def update
    game = find_in_studio(GameProject, params[:game_project_id])
    return if game.nil?
    return unless authorize_role!(User::STUDIO_ADMIN)

    @module = game.rule_modules.find(params[:id])
    if @module.update(module_params)
      redirect_to game_project_path(game)
    else
      @game_project = game
      prepare_game_page(game)
      render "game_projects/show", status: :unprocessable_entity
    end
  rescue ActiveRecord::RecordNotFound
    render plain: "not found", status: :not_found
  end

  private

  def module_params
    params.require(:rule_module).permit(:title)
  end

  def prepare_game_page(game)
    @public_version = game.rulebook_versions.find_by(status: RulebookVersion::STATUS_PUBLIC)
    @own_feedback = []
  end
end
