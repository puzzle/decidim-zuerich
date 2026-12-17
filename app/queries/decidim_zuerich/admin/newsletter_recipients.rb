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
        follower_ids = opt_in_exempt_follower_ids
        return recipients if follower_ids.empty?

        recipients_without_opt_in_check.where(id: recipients.pluck(:id) | follower_ids)
      end

      # Targeted processes whose followers skip the opt-in check.
      # Stored on the newsletter when it is delivered (see DecidimZuerich::Admin::DeliverNewsletter).
      def opt_in_exempt_processes
        return [] if @form.send_to_all_users || @form.send_to_verified_users || !@form.send_to_followers

        spaces.select do |space|
          space.is_a?(Decidim::ParticipatoryProcess) && space.follow_counts_as_newsletter_opt_in
        end
      end

      private

      # Same exclusions as Decidim's `recipients_base_query`, minus the opt-in.
      def recipients_without_opt_in_check
        Decidim::User.available
                     .where(organization: @form.current_organization)
                     .where.not(email: nil)
                     .confirmed
      end

      def opt_in_exempt_follower_ids
        processes = opt_in_exempt_processes
        return [] if processes.empty?

        Decidim::Follow.user_follower_ids_for_participatory_spaces(processes)
      end
    end
  end
end
