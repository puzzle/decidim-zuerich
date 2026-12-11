# frozen_string_literal: true

### Decidim Zuerich Override
#
# Created at: 2026-12-10
# Author: Thomas Burkhalter
# Ticket: https://github.com/puzzle/decidim-zuerich/issues/634
#
# Original:
#   Module: decidim-core
#   Class: app/controllers/decidim/newsletters_controller.rb
#
# Why?:
#   #634: Put the newsletter id into the unsubscribe token of the web view.
#
#   Original Code:
#   ```ruby
#   @encrypted_token = Decidim::NewsletterEncryptor.sent_at_encrypted(@user.id, newsletter.sent_at) if @user.present?
#   ```
#
#   #634: Unsubscribing from a newsletter that was sent to followers of processes with
#   `follow_counts_as_newsletter_opt_in` removes the user's follows on those processes
#   and keeps the platform-wide opt-in. Tokens without newsletter id (recipients who did
#   not follow such a process at send time, and tokens from before #634) get Decidim's
#   default: the opt-in is removed.
#
#   Expired links and links of users who already unsubscribed get their own page; Decidim's
#   page claims the settings were updated, contradicting its own error alert.
#
###

module DecidimZuerich
  # nodoc
  module NewslettersController
    def show
      @user = current_user
      @organization = current_organization

      raise ActionController::RoutingError, 'Not Found' unless newsletter.sent?
      return if @user.blank?

      newsletter_id = newsletter.id if newsletter.opt_in_exempt_follows(@user).exists?
      @encrypted_token = Decidim::NewsletterEncryptor.sent_at_encrypted(@user.id, newsletter.sent_at, newsletter_id)
    end

    def unsubscribe
      user_id, sent_at, newsletter_id = unsubscribe_token_parts
      return render_expired_unsubscribe_token unless Time.zone.at(sent_at.to_i) > 15.days.ago

      user = current_organization.users.find_by(id: user_id)
      # The newsletter id is only in the token if the user followed a targeted process with the
      # setting when it was sent. Such links never touch the opt-in, also when clicked again.
      newsletter_id.blank? ? unsubscribe_from_newsletters(user) : unfollow_opt_in_exempt_processes(user, newsletter_id)
    end

    private

    # "<user_id>-<sent_at>" (old tokens) or "<user_id>-<sent_at>-<newsletter_id>"
    def unsubscribe_token_parts
      Decidim::NewsletterEncryptor.sent_at_decrypted(params[:u]).split('-')
    end

    def render_expired_unsubscribe_token
      flash.now[:alert] = t('newsletters.unsubscribe.token_error', scope: 'decidim')
      render_unsubscribe_not_applied(:expired)
    end

    # Decidim renders its "we updated your subscription" page here, which contradicts the alert.
    def render_unsubscribe_not_applied(reason, status: :ok)
      @reason = reason
      render 'decidim_zuerich/newsletters/unsubscribe_not_applied', status:
    end

    def unfollow_opt_in_exempt_processes(user, newsletter_id)
      follows = Array(collection.find_by(id: newsletter_id)&.opt_in_exempt_follows(user))
      @unfollowed_processes = follows.map(&:followable)
      Decidim::Follow.transaction { follows.each(&:destroy!) }

      flash.now[:notice] = t('newsletters.unsubscribe.success', scope: 'decidim')
      render 'decidim_zuerich/newsletters/unsubscribe_follows'
    end

    # Decidim's default behaviour: remove the platform-wide opt-in.
    def unsubscribe_from_newsletters(user)
      Decidim::UnsubscribeSettings.call(user) do
        on(:ok) do
          flash.now[:notice] = t('newsletters.unsubscribe.success', scope: 'decidim')
        end

        on(:invalid) do
          flash.now[:alert] = t('newsletters.unsubscribe.error', scope: 'decidim')
          render_unsubscribe_not_applied(:already_unsubscribed, status: :unprocessable_entity)
        end
      end
    end
  end
end
