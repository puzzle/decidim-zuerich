# frozen_string_literal: true

# Boots this app (with all Decidim Zuerich overrides) and picks the parts of decidim-dev's
# test support that app specs need. Decidim's own `decidim/dev/test/base_spec_helper`
# is not used: it boots a generated dummy app, forces other locales and compiles
# Shakapacker before every example group.
ENV['RAILS_ENV'] = 'test'
ENV['DECIDIM_AVAILABLE_LOCALES'] ||= 'en,de,fr,it'
ENV['DECIDIM_DEFAULT_LOCALE'] ||= 'de'
ENV['DEFACE_ENABLED'] ||= 'true'

require_relative '../config/environment'
abort('The Rails environment is running in production mode!') if Rails.env.production?

require 'rspec/rails'
require 'decidim/dev'

decidim_rspec_support = File.join(Gem.loaded_specs['decidim-dev'].full_gem_path, 'lib/decidim/dev/test/rspec_support')
%w[factory_bot warden translation_helpers].each { |file| require "#{decidim_rspec_support}/#{file}" }
require 'decidim/core/test/factories'

ActiveRecord::Migration.maintain_test_schema!

RSpec.configure do |config|
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!
  config.include ActiveJob::TestHelper

  # Render real layouts without compiling Shakapacker assets (CI has no node setup).
  config.before do
    allow(Shakapacker.manifest).to receive(:lookup!) { |name| "/packs-test/#{name}" }
    allow(Shakapacker.manifest).to receive(:lookup_pack_with_chunks!) { |name, type:| ["/packs-test/#{name}.#{type}"] }
  end
end
