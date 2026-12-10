# frozen_string_literal: true

require 'rails_helper'

# #634: the unsubscribe token carries the newsletter id.
RSpec.describe Decidim::NewsletterMailer do
  let(:organization) { create(:organization) }
  let(:user) { create(:user, :confirmed, organization:) }
  let(:newsletter) { create(:newsletter, :sent, organization:) }

  it 'puts the newsletter id into the unsubscribe token' do
    mail = described_class.newsletter(user, newsletter)
    token = CGI.unescape(mail.body.decoded[/unsubscribe\?u=([^"&]+)/, 1])

    expect(Decidim::NewsletterEncryptor.sent_at_decrypted(token))
      .to eq("#{user.id}-#{newsletter.sent_at.to_i}-#{newsletter.id}")
  end
end
