# frozen_string_literal: true

### Decidim Zuerich Override
#
# Created at: 2026-12-17
# Author: Thomas Burkhalter
# Ticket: https://github.com/puzzle/decidim-zuerich/issues/634
#
# Original:
#   Module: decidim-admin
#   Class: app/commands/decidim/admin/deliver_newsletter.rb
#
# Why?:
#   #634: Pass the targeted processes whose followers skip the opt-in to the job, taken when the
#   recipients are taken. The job runs later; a setting changed in between must not change which
#   processes the unsubscribe links of this newsletter refer to.
#
#   Original Code:
#   ```ruby
#   NewsletterJob.perform_later(@newsletter, @form.as_json, recipients.map(&:id))
#   ```
#
###

module DecidimZuerich
  module Admin
    # nodoc
    module DeliverNewsletter
      private

      def send_newsletter!
        Decidim.traceability.perform_action!('deliver', @newsletter, current_user) do
          Decidim::Admin::NewsletterJob.perform_later(@newsletter, form_data, recipients.map(&:id))
        end
      end

      def form_data
        process_ids = Decidim::Admin::NewsletterRecipients.new(form).opt_in_exempt_processes.map(&:id)
        form.as_json.merge('follow_counts_as_newsletter_opt_in_process_ids' => process_ids)
      end
    end
  end
end
