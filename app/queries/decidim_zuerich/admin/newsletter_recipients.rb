# frozen_string_literal: true

### Decidim Zuerich Override
#
# Created at: 2026-12-10
# Author: Thomas Burkhalter
# Ticket: https://github.com/puzzle/decidim-zuerich/issues/634
#
# Original:
#   Module: decidim-admin
#   Class: app/queries/decidim/admin/newsletter_recipients.rb
#
# Why?:
#   #634: Followers of targeted participatory processes with
#   `follow_counts_as_newsletter_opt_in` receive follower newsletters without the
#   platform-wide newsletter opt-in (`newsletter_notifications_at`). All other
#   recipients (other target spaces, participants, private members, all users,
#   verified users) still need the opt-in. Admin preview and delivery both use
#   this query, so they share the rule.
#
###

module DecidimZuerich
  module Admin
    # nodoc
    module NewsletterRecipients
      def query
        recipients = super
        processes = opt_in_exempt_processes
        return recipients if processes.empty?

        # Decidim's own exclusions (blocked, deleted, unconfirmed, other organizations), minus the opt-in
        base = recipients_base_query.unscope(where: :newsletter_notifications_at)
        exempt_followers = Decidim::Follow.where(followable: processes).select(:decidim_user_id)
        base.where(id: recipients.select(:id)).or(base.where(id: exempt_followers))
      end

      # Targeted processes whose followers skip the opt-in check.
      # Stored on the newsletter when it is delivered (see DecidimZuerich::Admin::DeliverNewsletter).
      def opt_in_exempt_processes
        return [] if @form.send_to_all_users || @form.send_to_verified_users || !@form.send_to_followers

        spaces.select do |space|
          space.is_a?(Decidim::ParticipatoryProcess) && space.follow_counts_as_newsletter_opt_in
        end
      end
    end
  end
end
