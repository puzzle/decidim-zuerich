# frozen_string_literal: true

### Decidim Zuerich Override
#
# Created at: 2026-12-10
# Author: Thomas Burkhalter
# Ticket: https://github.com/puzzle/decidim-zuerich/issues/634
#
# Original:
#   Module: decidim-admin
#   Class: app/jobs/decidim/admin/newsletter_job.rb
#
# Why?:
#   #634: Store the targeted processes whose followers got the newsletter without the
#   platform-wide opt-in, as they were when the admin delivered it. The unsubscribe link
#   of this newsletter removes the follows on exactly these processes.
#
###

module DecidimZuerich
  module Admin
    # nodoc
    module NewsletterJob
      private

      # Taken with the recipients when the admin delivered (see DecidimZuerich::Admin::DeliverNewsletter).
      def extended_data
        process_ids = Array(@form['follow_counts_as_newsletter_opt_in_process_ids'])
        super.merge(follow_counts_as_newsletter_opt_in_process_ids: process_ids)
      end
    end
  end
end
