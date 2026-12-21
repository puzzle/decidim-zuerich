# frozen_string_literal: true

require 'rails_helper'

# Runs Deface's own checks on every Deface override: the template exists, the selector still matches,
# and the matched source still equals the override's `original` (Deface itself only logs that).
# Our overrides must pass and must declare `original`. Overrides from other modules only produce
# warnings (GitHub annotations in CI), so we can report them to the module maintainers.
# The module keeps the checks' constants and helpers off Object.
module DefaceOverrideChecks
  include Deface::TemplateHelper

  # Deface discards the result of validate_original; keep it per override.
  module RecordOriginal
    attr_accessor :original_valid

    def validate_original(match)
      self.original_valid = super
    end
  end
  Deface::Override.prepend(RecordOriginal)

  OURS, OTHERS =
    Deface::Override
    .all
    .values
    .flat_map(&:values)
    .partition { |override| override.railtie_class == Rails.application.class.name }

  # Other modules' overrides the project lead decided to leave as they are, to silence their warnings.
  # Delete an entry once the module fixed it. 'virtual_path: name' => 'upstream issue or the reason', e.g.
  #   IGNORED_MODULE_OVERRIDES = {
  #     'layouts/decidim/_head: geo_set_meta_scale' => 'https://github.com/<org>/<module>/issues/<n>'
  #   }.freeze
  IGNORED_MODULE_OVERRIDES = {}.freeze

  RSpec.describe 'Deface overrides' do
    include DefaceOverrideChecks

    OURS.each do |override|
      it "#{override.args[:virtual_path]}: #{override.name}" do
        problems = problems_by_override(override.args[:virtual_path]).fetch(override)
        problems << 'no `original` declared' if problems.empty? && override.original_valid.nil?

        expect(problems).to be_empty, "Deface override '#{override.name}' needs review: #{problems.join('; ')}"
      end
    end

    it 'reports problems of overrides from other modules as warnings only' do
      warnings = []
      OTHERS.map { |override| override.args[:virtual_path] }.uniq.each do |virtual_path|
        problems_by_override(virtual_path).each do |override, problems|
          key = "#{virtual_path}: #{override.name}"
          next if problems.empty? || OURS.include?(override) || IGNORED_MODULE_OVERRIDES.key?(key)

          warnings << key
          annotate("Deface override from #{override.railtie_class}", "#{key}: #{problems.join('; ')}")
        end
      end
      # Pending (yellow) locally too, instead of only the ::warning line between the dots
      skip(<<~MSG) if warnings.any?
        Deface overrides from other modules no longer apply, so the features they add are silently missing.
               Bring this list to the project lead, who decides whether we spend time on it: fix it, report it
               upstream, or add it to IGNORED_MODULE_OVERRIDES (deface_overrides_spec.rb) with the reason.
        #{warnings.map { |key| "         - #{key}" }.join("\n")}
      MSG
    end
  end

  private

  # GitHub Actions turns this into a warning annotation on the run. It must start a line,
  # and RSpec's progress dots don't end theirs.
  def annotate(title, message)
    $stdout.puts "\n::warning title=#{title}::#{message}"
  end

  # Applies all overrides of a template and returns { override => [problems] }
  def problems_by_override(virtual_path)
    overrides = Deface::Override.find(virtual_path:).each { |override| override.original_valid = nil }
    load_template_source(virtual_path, false, true)
    overrides.index_with { |override| problems(override) }
  rescue ActionView::MissingTemplate
    overrides.index_with { ["template #{virtual_path} not found"] }
  end

  def problems(override)
    [
      ("selector no longer matches: #{override.selector}" if override.failure),
      ('matched source changed since `original`' if override.original_valid == false)
    ].compact
  end
end
