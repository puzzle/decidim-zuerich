# frozen_string_literal: true

require 'rails_helper'

# #634: the unsubscribe token carries the newsletter id, with every newsletter template.
RSpec.describe Decidim::NewsletterMailer do
  let(:organization) { create(:organization) }
  let(:user) { create(:user, :confirmed, organization:) }
  let(:newsletter) { create(:newsletter, :sent, organization:) }

  shared_examples 'a newsletter with the newsletter id in its unsubscribe token' do
    it 'renders and puts the newsletter id into the unsubscribe token' do
      mail = described_class.newsletter(user, newsletter)
      token = CGI.unescape(mail.body.decoded[/unsubscribe\?u=([^"&]+)/, 1])

      expect(Decidim::NewsletterEncryptor.sent_at_decrypted(token))
        .to eq("#{user.id}-#{newsletter.sent_at.to_i}-#{newsletter.id}")
    end
  end

  it_behaves_like 'a newsletter with the newsletter id in its unsubscribe token'

  %w[multi_tenant test].each do |template|
    context "with the #{template} template" do
      before { newsletter.template.update!(manifest_name: template) }

      it_behaves_like 'a newsletter with the newsletter id in its unsubscribe token'
    end
  end
end
