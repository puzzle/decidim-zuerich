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
      return render_expired_unsubscribe_token unless Time.zone.at(sent_at.to_i) > 15.days.ago

      user = Decidim::User.find_by(decidim_organization_id: current_organization.id, id: user_id)
      follows = opt_in_exempt_follows(user, newsletter_id).to_a
      follows.any? ? unfollow_opt_in_exempt_processes(follows) : unsubscribe_from_newsletters(user)
    end

    private

    # "<user_id>-<sent_at>" (old tokens) or "<user_id>-<sent_at>-<newsletter_id>"
    def unsubscribe_token_parts
      Decidim::NewsletterEncryptor.sent_at_decrypted(params[:u]).split('-')
    end

    def render_expired_unsubscribe_token
      flash.now[:alert] = t('newsletters.unsubscribe.token_error', scope: 'decidim')
      render action: :unsubscribe
    end

    def opt_in_exempt_follows(user, newsletter_id)
      return Decidim::Follow.none if user.nil? || newsletter_id.blank?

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
          render action: :unsubscribe, status: :unprocessable_entity
        end
      end
    end
  end
end
