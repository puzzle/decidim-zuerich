# frozen_string_literal: true

### Decidim Zuerich Override
#
# Created at: 2026-12-11
# Author: Thomas Burkhalter
# Ticket: https://github.com/puzzle/decidim-zuerich/issues/634
#
# Original:
#   Module: decidim-core
#   Class: app/models/decidim/newsletter.rb
#
# Why?:
#   #634: Follows of a user on the targeted processes whose followers received this
#   newsletter without the platform-wide opt-in (stored at send time by
#   DecidimZuerich::Admin::NewsletterJob). Used for the unsubscribe token and the unsubscribe.
#
###

Decidim::Newsletter.class_eval do
  def opt_in_exempt_follows(user)
    process_ids = extended_data[DecidimZuerich::Admin::NewsletterJob::OPT_IN_EXEMPT_PROCESS_IDS_KEY]
    return Decidim::Follow.none if process_ids.blank?

    Decidim::Follow.where(user:, followable: Decidim::ParticipatoryProcess.where(organization:, id: process_ids))
  end
end
