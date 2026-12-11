# frozen_string_literal: true

### Decidim Zuerich Override
#
# Created at: 2026-12-10
# Author: Thomas Burkhalter
# Ticket: https://github.com/puzzle/decidim-zuerich/issues/634
#
# Original:
#   Module: decidim-core
#   Class: lib/decidim/newsletter_encryptor.rb
#
# Why?:
#   #634: The unsubscribe token also carries the newsletter id
#   ("<user_id>-<sent_at>-<newsletter_id>"), so the unsubscribe can resolve the exact
#   newsletter instead of guessing it from sent_at. The first two parts are unchanged,
#   so tokens sent before this change keep working until they expire.
#
###

Decidim::NewsletterEncryptor.class_eval do
  def self.sent_at_encrypted(user_id, sent_at, newsletter_id = nil)
    crypt_data.encrypt_and_sign([user_id, sent_at.to_i, newsletter_id].compact.join('-'))
  end
end
