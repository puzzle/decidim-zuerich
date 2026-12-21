# frozen_string_literal: true

### Decidim Zuerich Override
#
# Created at: 2026-12-10
# Author: Thomas Burkhalter
# Ticket: https://github.com/puzzle/decidim-zuerich/issues/634
#
# Original:
#   Module: decidim-core
#   Class: app/mailers/decidim/newsletter_mailer.rb
#
# Why?:
#   #634: Put the newsletter id into the unsubscribe token of the mail, if the recipient
#   follows a targeted process whose followers get this newsletter without the opt-in.
#   `newsletter` sets the default token and then calls `mail`, which renders the templates,
#   so the token is replaced in `mail` before the rendering.
#
#   Original Code (in `newsletter`):
#   ```ruby
#   @encrypted_token = Decidim::NewsletterEncryptor.sent_at_encrypted(@user.id, @newsletter.sent_at)
#   ```
#
###

module DecidimZuerich
  # Prepended to Decidim::NewsletterMailer (PREPENDS in config/initializers/decidim_zuerich_customization.rb)
  module NewsletterMailer
    private

    def mail(...)
      # Previews pass a Decidim::Admin::FakeNewsletter and get an expired token anyway (sent_at nil).
      if !@preview && @newsletter.opt_in_exempt_follows(@user).exists?
        @encrypted_token =
          Decidim::NewsletterEncryptor.sent_at_encrypted(@user.id, @newsletter.sent_at, @newsletter.id)
      end
      super
    end
  end
end
