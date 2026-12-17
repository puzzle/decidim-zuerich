# frozen_string_literal: true

# Decidim Zuerich Override
#
# Created at: 2026-02-16
# Author: Thomas Burkhalter
#
# Original: Not applicable
#
# Why?:
#   New admins (organization admins and space admins) get the close_meeting_reminder
#   notification switched off by default, so it does not spam everyone.
#
#   Replaces an `sql.active_record` subscriber that saved the user from inside its own INSERT:
#   the save indexed the user for search before Decidim's after_create did, so creating an
#   organization admin failed with "Locale has already been taken".
#
#   Included in Decidim::User and the space user role models in
#   config/initializers/decidim_zuerich_customization.rb.
module DecidimZuerich
  # nodoc
  module CloseMeetingReminderDefault
    extend ActiveSupport::Concern

    included do
      if self <= Decidim::UserBaseEntity
        before_create -> { DecidimZuerich::CloseMeetingReminderDefault.apply(self) }, if: :admin?
      else
        after_create lambda {
          next unless role == 'admin'

          DecidimZuerich::CloseMeetingReminderDefault.apply(user)
          user.save! if user.changed?
        }
      end
    end

    def self.apply(user)
      user.notification_settings['close_meeting_reminder'] ||= '0'
    end
  end
end
