# frozen_string_literal: true

### Decidim Zuerich Override
#
# Created at: 2026-12-17
# Author: Thomas Burkhalter
#
# Original:
#   Module: decidim-core
#   Class: app/controllers/decidim/newsletters_controller.rb
#
# Why?:
#   Decidim raises (500) on a missing or tampered unsubscribe link and on a link of a user
#   that no longer exists. Expired links and users who already unsubscribed get Decidim's
#   "we updated your subscription preferences" page right below its own error alert.
#   These cases get their own page saying that nothing was changed.
#
#   Decidim unsubscribes when the link is opened (GET). Mail link scanners (e.g. Outlook Safe
#   Links) open links in newsletters, which unsubscribed people who never clicked. Opening the
#   link now asks; the button posts to the same path (route in config/routes.rb).
#
#   #634: Put the newsletter id into the unsubscribe token of the web view.
#
#   Original Code:
#   ```ruby
#   @encrypted_token = Decidim::NewsletterEncryptor.sent_at_encrypted(@user.id, newsletter.sent_at) if @user.present?
#   ```
#
#   #634: Unsubscribing from a newsletter that was sent to followers of processes with
#   `follow_counts_as_newsletter_opt_in` removes the user's follows on those processes
#   and keeps the platform-wide opt-in. Users following none of them (or old tokens
#   without newsletter id) get Decidim's default: the opt-in is removed.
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

      @encrypted_token = Decidim::NewsletterEncryptor.sent_at_encrypted(@user.id, newsletter.sent_at, newsletter.id)
    end

    def unsubscribe
      user_id, sent_at, newsletter_id = unsubscribe_token_parts
      user = current_organization.users.find_by(id: user_id) if user_id.present?
      return render_unsubscribe_not_applied(:invalid, status: :unprocessable_entity) if user.nil?
      return render_expired_unsubscribe_token if unsubscribe_token_expired?(sent_at)
      return render 'decidim_zuerich/newsletters/unsubscribe_confirm' if request.get?

      follows = opt_in_exempt_follows(user, newsletter_id).to_a
      follows.any? ? unfollow_opt_in_exempt_processes(follows) : unsubscribe_from_newsletters(user)
    end

    private

    # "<user_id>-<sent_at>" (old tokens) or "<user_id>-<sent_at>-<newsletter_id>";
    # empty for a missing, tampered or foreign link
    def unsubscribe_token_parts
      Decidim::NewsletterEncryptor.sent_at_decrypted(params[:u].to_s).to_s.split('-')
    rescue ActiveSupport::MessageEncryptor::InvalidMessage
      []
    end

    # Decidim's rule: unsubscribe links work for 15 days
    def unsubscribe_token_expired?(sent_at)
      Time.zone.at(sent_at.to_i) <= 15.days.ago
    end

    def render_expired_unsubscribe_token
      flash.now[:alert] = t('newsletters.unsubscribe.token_error', scope: 'decidim')
      render_unsubscribe_not_applied(:expired)
    end

    def render_unsubscribe_not_applied(reason, status: :ok)
      @reason = reason
      render 'decidim_zuerich/newsletters/unsubscribe_not_applied', status:
    end

    def opt_in_exempt_follows(user, newsletter_id)
      return Decidim::Follow.none if newsletter_id.blank?

      newsletter = collection.find_by(id: newsletter_id)
      process_ids = newsletter&.extended_data&.dig('follow_counts_as_newsletter_opt_in_process_ids')
      return Decidim::Follow.none if process_ids.blank?

      processes = Decidim::ParticipatoryProcess.where(organization: current_organization, id: process_ids)
      Decidim::Follow.where(user:, followable: processes)
    end

    def unfollow_opt_in_exempt_processes(follows)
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
