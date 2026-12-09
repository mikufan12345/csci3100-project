class RulebookVersionsController < ApplicationController
  include GamePage

  before_action :authenticate_user!

  def show
    @version = version_in_studio
    return if @version.nil?
  end

  def create
    game = find_in_studio(GameProject, params[:game_project_id])
    return if game.nil?
    return unless authorize_role!(User::STUDIO_ADMIN)

    version = game.rulebook_versions.new(
      status: 0,
      summary: params.dig(:rulebook_version, :summary).to_s,
      version_number: (game.rulebook_versions.maximum(:version_number) || 0) + 1
    )
    modules = draft_modules(game)

    if modules.nil? || !version.valid?
      version.errors.add(:base, "select at least one module belonging to this game") if modules.nil?
      return render_draft_error(game, version)
    end

    RulebookVersion.transaction do
      version.save!
      modules.each do |rule_module|
        version.rulebook_inclusions.create!(rule_module: rule_module)
      end
    end

    redirect_to game_project_path(game)
  rescue ActiveRecord::RecordInvalid
    render_draft_error(game, version)
  rescue ActiveRecord::RecordNotUnique
    version.errors.add(:base, "that version number was just saved; reload and try again")
    render_draft_error(game, version)
  end

  def update
    @version = version_in_studio
    return if @version.nil?
    return unless authorize_role!(User::STUDIO_ADMIN)

    if @version.update(version_params)
      redirect_to game_project_path(@version.game_project)
    else
      render plain: @version.errors.full_messages.join("\n"), status: :unprocessable_entity
    end
  end

  def publish
    @version = version_in_studio
    return if @version.nil?
    return unless authorize_role!(User::STUDIO_ADMIN)

    replacements = replacement_params
    if replacements.nil?
      @version.errors.add(:base, "module ids must be positive integers")
      return render plain: @version.errors.full_messages.join("\n"), status: :unprocessable_entity
    end

    service = PublishRulebookVersion.new(
      version: @version,
      deprecate_module_ids: Array(params[:deprecate_ids]),
      replacements: replacements
    )

    if service.call
      redirect_to game_project_path(@version.game_project)
    else
      message = service.failure_message.presence ||
                @version.errors.full_messages.presence&.join("\n") ||
                "cannot publish"
      render plain: message, status: :unprocessable_entity
    end
  end

  private

  def draft_modules(game)
    raw_ids = Array(params[:module_ids]).map { |id| Integer(id.to_s, 10, exception: false) }
    return if raw_ids.any?(&:nil?)

    ids = raw_ids.uniq
    return if ids.empty? || ids.any? { |id| id <= 0 }

    modules = game.rule_modules.where(id: ids).to_a
    return if modules.size != ids.size

    modules
  end

  def render_draft_error(game, version)
    load_game_page(game)
    @draft = version
    render "game_projects/show", status: :unprocessable_entity
  end

  def version_in_studio
    RulebookVersion.joins(:game_project).merge(@studio.game_projects).find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render plain: "not found", status: :not_found
    nil
  end

  def version_params
    params.require(:rulebook_version).permit(:summary)
  end

  def replacement_params
    raw = params[:replacements]
    return {} if raw.blank?
    return nil unless raw.is_a?(ActionController::Parameters) || raw.is_a?(Hash)

    pairs = raw.respond_to?(:to_unsafe_h) ? raw.to_unsafe_h : raw
    pairs.reject { |_old_id, new_id| new_id.blank? }
  end
end
