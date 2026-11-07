# frozen_string_literal: true

# decidim_awesome 0.14 (Decidim 0.31) adds `link_admin_to_system_admins`, enabled by default:
# an org admin whose email matches a /system admin is logged into /system without a password.
# :disabled only hides the button; the action itself is blocked by
# app/overrides/decidim_awesome/admin/checks_controller_override.rb.
Decidim::DecidimAwesome.configure do |config|
  config.link_admin_to_system_admins = :disabled
end
