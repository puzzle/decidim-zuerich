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
      # Key in the form data passed to the job and in the extended_data of the newsletter.
      OPT_IN_EXEMPT_PROCESS_IDS_KEY = 'follow_counts_as_newsletter_opt_in_process_ids'

      private

      # Taken with the recipients when the admin delivered (see DecidimZuerich::Admin::DeliverNewsletter).
      # Jobs enqueued before #634 lack the key; Newsletter#opt_in_exempt_follows treats that as none.
      def extended_data
        super.merge(@form.slice(OPT_IN_EXEMPT_PROCESS_IDS_KEY))
      end
    end
  end
end
