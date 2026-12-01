# frozen_string_literal

require "json"

# Reads SimpleCov's result set and applies the project's app/ coverage gate.
# Kept outside app/ so it does not affect the coverage it measures.
class CoverageGate
  THRESHOLD = 80.0

  Result = Struct.new(:covered, :total, :percent, :failure_message, keyword_init: true) do
    def passed? = failure_message.nil? && percent >= THRESHOLD

    def message
      failure_message || format("Combined app/ coverage %d / %d (%.2f%%)", covered, total, percent)
    end
  end

  def initialize(resultset_path:, required_suites: [])
    @resultset_path = resultset_path
    @required_suites = Array(required_suites)
  end

  def call
    return failure("coverage result set is missing: #{@resultset_path}") unless File.exist?(@resultset_path)

    resultset = JSON.parse(File.read(@resultset_path))
    missing = @required_suites - resultset.keys
    return failure("missing coverage results: #{missing.join(', ')}") if missing.any?

    lines = union_lines(resultset)
    total = lines.values.sum { |by_line| by_line.size }
    return failure("coverage result set has no app/ lines") if total.zero?

    covered = lines.values.sum { |by_line| by_line.values.count(true) }
    percent = covered.to_f / total * 100
    return Result.new(covered: covered, total: total, percent: percent) if percent >= THRESHOLD

    Result.new(
      covered: covered,
      total: total,
      percent: percent,
      failure_message: "Combined app/ coverage #{covered} / #{total} (#{format('%.2f', percent)}%) " \
                       "is below the 80% target"
    )
  rescue JSON::ParserError, TypeError
    failure("coverage result set is not valid JSON")
  end

  private

  def union_lines(resultset)
    lines = {}
    resultset.each_value do |result|
      result.fetch("coverage", {}).each do |path, file|
        by_line = (lines[path] ||= {})
        Array(file["lines"]).each_with_index do |hits, index|
          next unless hits.is_a?(Integer)

          by_line[index] ||= hits.positive?
        end
      end
    end
    lines
  end

  def failure(message)
    Result.new(covered: 0, total: 0, percent: 0.0, failure_message: message)
  end
end
