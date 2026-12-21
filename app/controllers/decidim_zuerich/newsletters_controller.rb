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
#   #634: Unsubscribing from a newsletter that was sent to followers of processes with
#   `follow_counts_as_newsletter_opt_in` removes the user's follows on those processes
#   and keeps the platform-wide opt-in. Tokens without newsletter id (recipients who did
#   not follow such a process at send time, and tokens from before #634) get Decidim's
#   default: the opt-in is removed. If they still follow processes with the setting, the page
#   lists them: their newsletters keep coming until the user stops following them.
#
###

module DecidimZuerich
  # nodoc
  module NewslettersController
    def show
      super
      return unless @user && newsletter.opt_in_exempt_follows(@user).exists?

      @encrypted_token = Decidim::NewsletterEncryptor.sent_at_encrypted(@user.id, newsletter.sent_at, newsletter.id)
    end

    def unsubscribe
      user_id, sent_at, newsletter_id = unsubscribe_token_parts
      user = current_organization.users.find_by(id: user_id) if user_id.present?
      return render_unsubscribe_not_applied(:invalid, status: :unprocessable_entity) if user.nil?
      return render_expired_unsubscribe_token if unsubscribe_token_expired?(sent_at)
      # The newsletter id is only in the token if the user followed a targeted process with the
      # setting when it was sent. Such links never touch the opt-in, also when clicked again.
      return unfollow_opt_in_exempt_processes(user, newsletter_id) if newsletter_id.present?
      # Only POST changes anything: HEAD runs the GET route (request_method stays HEAD) and skips the CSRF check.
      return render 'decidim_zuerich/newsletters/unsubscribe_confirm' unless request.post?

      unsubscribe_from_newsletters(user)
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

    # Unfollows the targeted processes with the setting; the pages name them. GET and HEAD only ask
    # (only POST destroys); with nothing left to unfollow every method gets the "already unfollowed" page.
    def unfollow_opt_in_exempt_processes(user, newsletter_id)
      follows = opt_in_exempt_follows(user, newsletter_id)
      @processes_to_unfollow = @unfollowed_processes = follows.map(&:followable)
      return render 'decidim_zuerich/newsletters/unsubscribe_confirm' if follows.any? && !request.post?

      Decidim::Follow.transaction { follows.each(&:destroy!) }

      flash.now[:notice] = t('newsletters.unsubscribe.success', scope: 'decidim') if follows.any?
      render 'decidim_zuerich/newsletters/unsubscribe_follows'
    end

    def opt_in_exempt_follows(user, newsletter_id)
      Array(collection.find_by(id: newsletter_id)&.opt_in_exempt_follows(user))
    end

    # Decidim's default behaviour: remove the platform-wide opt-in.
    def unsubscribe_from_newsletters(user)
      Decidim::UnsubscribeSettings.call(user) do
        on(:ok) do
          flash.now[:notice] = t('newsletters.unsubscribe.success', scope: 'decidim')
          render_kept_follows(user)
        end

        on(:invalid) do
          flash.now[:alert] = t('newsletters.unsubscribe.error', scope: 'decidim')
          render_unsubscribe_not_applied(:already_unsubscribed, status: :unprocessable_entity)
        end
      end
    end

    # Newsletters of followed processes with the setting keep reaching the user without the opt-in.
    def render_kept_follows(user)
      @still_followed_processes = Decidim::ParticipatoryProcess
                                  .joins(:follows)
                                  .where(organization: current_organization, follow_counts_as_newsletter_opt_in: true,
                                         decidim_follows: { decidim_user_id: user.id }).to_a
      render 'decidim_zuerich/newsletters/unsubscribe_keeps_follows' if @still_followed_processes.any?
    end
  end
end
