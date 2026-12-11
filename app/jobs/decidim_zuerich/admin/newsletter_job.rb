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
#   platform-wide opt-in, as they were at send time. The unsubscribe link of this
#   newsletter removes the follows on exactly these processes.
#
###

module DecidimZuerich
  module Admin
    # nodoc
    module NewsletterJob
      private

      def extended_data
        form = Decidim::Admin::SelectiveNewsletterForm.from_params(@form)
                                                      .with_context(current_organization: @newsletter.organization)
        processes = Decidim::Admin::NewsletterRecipients.new(form).opt_in_exempt_processes

        super.merge(follow_counts_as_newsletter_opt_in_process_ids: processes.map(&:id))
      end
    end
  end
end
