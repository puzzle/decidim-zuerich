# frozen_string_literal: true

# Boots this app (with all Decidim Zuerich overrides) and picks the parts of decidim-dev's
# test support that app specs need. Decidim's own `decidim/dev/test/base_spec_helper`
# is not used: it boots a generated dummy app, forces other locales and compiles
# Shakapacker before every example group.
ENV['RAILS_ENV'] = 'test'
ENV['DECIDIM_AVAILABLE_LOCALES'] ||= 'en,de,fr,it'
ENV['DECIDIM_DEFAULT_LOCALE'] ||= 'de'

require_relative '../config/environment'
abort('The Rails environment is running in production mode!') if Rails.env.production?

require 'rspec/rails'
%w[factory_bot warden translation_helpers].each { |file| require "decidim/dev/test/rspec_support/#{file}" }
require 'decidim/core/test/factories'

# CI migrates the test database itself. Rails' own reset would drop the database it is connected to there.
unless ENV['CI']
  ActiveRecord::Migration.maintain_test_schema!
  # Booting already read the columns of some models; after a reload (another branch's schema) they are stale.
  ActiveRecord::Base.descendants.each(&:reset_column_information)
end

RSpec.configure do |config|
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!
  config.include ActiveJob::TestHelper

  # Render real layouts without compiling Shakapacker assets (CI has no node setup).
  config.before do
    # The bang variants call these, so both are covered.
    allow(Shakapacker.manifest).to receive(:lookup) { |name, _pack_type = {}| "/packs-test/#{name}" }
    allow(Shakapacker.manifest).to receive(:lookup_pack_with_chunks) do |name, pack_type = {}|
      ["/packs-test/#{name}.#{pack_type[:type]}"]
    end
  end
end
