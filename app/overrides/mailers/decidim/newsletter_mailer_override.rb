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
#
#   Original Code:
#   ```ruby
#   @encrypted_token = Decidim::NewsletterEncryptor.sent_at_encrypted(@user.id, @newsletter.sent_at)
#   ```
#
###

Decidim::NewsletterMailer.class_eval do
  # Verbatim copy of the original method except the token line, keep it diffable.
  def newsletter(user, newsletter, preview = nil) # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    return if user.email.blank?

    @organization = user.organization
    @newsletter = newsletter
    @user = user
    @preview = preview

    @custom_url_for_mail_root =
      if @preview
        '#'
      elsif Decidim.config.track_newsletter_links
        custom_url_for_mail_root(@organization, @newsletter.id)
      end
    # Previews pass a Decidim::Admin::FakeNewsletter and get an expired token anyway (sent_at nil).
    newsletter_id = @newsletter.id if !@preview && @newsletter.opt_in_exempt_follows(@user).exists?
    @encrypted_token = Decidim::NewsletterEncryptor.sent_at_encrypted(@user.id, @newsletter.sent_at, newsletter_id)

    with_user(user) do
      uninterpolated_subject =
        @newsletter.subject[I18n.locale.to_s].presence || @newsletter.subject[@organization.default_locale]

      @subject = parse_interpolations(uninterpolated_subject, user, @newsletter.id)

      mail(to: "#{user.name} <#{user.email}>", subject: @subject)
    end
  end
end
