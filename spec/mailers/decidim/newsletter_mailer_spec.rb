# frozen_string_literal: true

require 'rails_helper'

# #634: the unsubscribe token carries the newsletter id for followers of a targeted process
# with follow_counts_as_newsletter_opt_in, with every newsletter template.
RSpec.describe Decidim::NewsletterMailer do
  let(:organization) { create(:organization) }
  let(:user) { create(:user, :confirmed, organization:) }
  let(:flagged) { create(:participatory_process, organization:, follow_counts_as_newsletter_opt_in: true) }
  let(:newsletter) do
    extended_data = { 'follow_counts_as_newsletter_opt_in_process_ids' => [flagged.id] }
    create(:newsletter, :sent, organization:, extended_data:)
  end

  def decrypted_token
    mail = described_class.newsletter(user, newsletter)
    Decidim::NewsletterEncryptor.sent_at_decrypted(CGI.unescape(mail.body.decoded[/unsubscribe\?u=([^"&]+)/, 1]))
  end

  shared_examples 'a newsletter with the newsletter id in the token of followers' do
    it 'puts the newsletter id into the token' do
      create(:follow, user:, followable: flagged)

      expect(decrypted_token).to eq("#{user.id}-#{newsletter.sent_at.to_i}-#{newsletter.id}")
    end
  end

  it_behaves_like 'a newsletter with the newsletter id in the token of followers'

  it 'keeps the default token for recipients not following a targeted process with the setting' do
    expect(decrypted_token).to eq("#{user.id}-#{newsletter.sent_at.to_i}")
  end

  it 'keeps the default token for followers of a process with the setting that was not stored with the newsletter' do
    other_flagged = create(:participatory_process, organization:, follow_counts_as_newsletter_opt_in: true)
    create(:follow, user:, followable: other_flagged)

    expect(decrypted_token).to eq("#{user.id}-#{newsletter.sent_at.to_i}")
  end

  %w[multi_tenant test].each do |template|
    context "with the #{template} template" do
      before { newsletter.template.update!(manifest_name: template) }

      it_behaves_like 'a newsletter with the newsletter id in the token of followers'
    end
  end

  Decidim.content_blocks.for(:newsletter_template).each do |manifest|
    it "renders the admin preview of the #{manifest.name} template" do
      preview = Decidim::Admin::FakeNewsletter.new(organization, manifest)

      expect(described_class.newsletter(user, preview, true).body.decoded).to include('unsubscribe')
    end
  end
end
