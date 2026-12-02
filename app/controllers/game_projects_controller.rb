class GameProjectsController < ApplicationController
  # StudioIsolationEnforcer comes in via ApplicationController:
  # @studio is already resolved before each action.
  # Guests are redirected to the sign-in page for every page but the public index.
  before_action :authenticate_user!, except: [:index]

  def index
    @game_projects = @studio ? @studio.game_projects.order(:title) : GameProject.none
    filter_by_title
  end

  def show
    # Outside a studio -> RecordNotFound -> 404, as if the game doesn't exist
    @game_project = find_in_studio(GameProject, params[:id])
    return if @game_project.nil?

    load_game_page(@game_project)
  end

  def update
    @game_project = find_in_studio(GameProject, params[:id])
    return if @game_project.nil?
    return unless authorize_role!(User::STUDIO_ADMIN)

    if @game_project.update(game_params)
      redirect_to @game_project, notice: "Game renamed."
    else
      load_game_page(@game_project)
      render :show, status: :unprocessable_entity
    end
  end

  def new
    if authorize_role!(User::STUDIO_ADMIN)
      @game_project = @studio.game_projects.build
    end
  end

  def create
    if authorize_role!(User::STUDIO_ADMIN)
      @game_project = @studio.game_projects.new(game_params)

      if @game_project.save
        redirect_to @game_project, notice: "Game created."
      else
        # The failed build stays on the in-memory association. Drop it so a
        # later read of this studio matches the database.
        @studio.game_projects.reset
        render :new, status: :unprocessable_entity
      end
    end
  end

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

  # The search box on the games page: a case-insensitive title filter that
  # can only ever see the signed-in studio's games.
  def filter_by_title
    query = params[:q].to_s.strip
    return if query.empty?

    escaped = query.gsub(/[\\%_]/) { |wildcard| "\\#{wildcard}" }
    @game_projects = @game_projects.where("game_projects.title ILIKE :query", query: "%#{escaped}%")
  end

  def game_params
    params.require(:game_project).permit(:title)
  end
end