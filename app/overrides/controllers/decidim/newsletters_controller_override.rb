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
###

Decidim::NewslettersController.class_eval do
  def show
    @user = current_user
    @organization = current_organization

    raise ActionController::RoutingError, 'Not Found' unless newsletter.sent?

    return if @user.blank?

    @encrypted_token = Decidim::NewsletterEncryptor.sent_at_encrypted(@user.id, newsletter.sent_at, newsletter.id)
  end
end
