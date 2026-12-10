# frozen_string_literal: true

require 'rails_helper'

# #634: newsletter id in the web view token, and unsubscribe removing follows of the
# targeted processes with follow_counts_as_newsletter_opt_in.
RSpec.describe 'Newsletters' do
  let(:organization) { create(:organization) }
  let(:user) { create(:user, :confirmed, organization:, newsletter_notifications_at: Time.current) }
  let(:flagged) { create(:participatory_process, organization:, follow_counts_as_newsletter_opt_in: true) }
  let(:other_flagged) { create(:participatory_process, organization:, follow_counts_as_newsletter_opt_in: true) }
  let(:unrelated) { create(:participatory_process, organization:) }
  let(:stored_process_ids) { [flagged.id, other_flagged.id] }
  let(:newsletter) do
    extended_data = { 'send_to_followers' => true,
                      'follow_counts_as_newsletter_opt_in_process_ids' => stored_process_ids }
    create(:newsletter, :sent, organization:, extended_data:)
  end

  before do
    https!
    host! organization.host
  end

  def token(sent_at: newsletter.sent_at, newsletter_id: newsletter.id)
    Decidim::NewsletterEncryptor.sent_at_encrypted(user.id, sent_at, newsletter_id)
  end

  def follow(*processes)
    processes.each { create(:follow, user:, followable: _1) }
  end

  def followed_processes
    Decidim::Follow.where(user:).map(&:followable)
  end

  describe 'GET /newsletters/:id' do
    it 'puts the newsletter id into the unsubscribe token' do
      login_as user, scope: :user
      get "/newsletters/#{newsletter.id}"

      encrypted = CGI.unescape(response.body[/unsubscribe\?u=([^"&]+)/, 1])
      expect(Decidim::NewsletterEncryptor.sent_at_decrypted(encrypted))
        .to eq("#{user.id}-#{newsletter.sent_at.to_i}-#{newsletter.id}")
    end

    it 'shows no unsubscribe link to anonymous visitors' do
      get "/newsletters/#{newsletter.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('unsubscribe?u=')
    end
  end

  describe 'GET /newsletters/unsubscribe' do
    subject(:unsubscribe) { get '/newsletters/unsubscribe', params: { u: token } }

    context 'when following targeted processes with the setting' do
      before { follow(flagged, other_flagged, unrelated) }

      it 'removes those follows and keeps the opt-in' do
        expect { unsubscribe }.to change { flagged.reload.follows_count }.by(-1)

        expect(followed_processes).to contain_exactly(unrelated)
        expect(user.reload.newsletter_notifications_at).to be_present
        expect(response).to have_http_status(:ok)
      end

      it 'names the processes, escaped' do
        flagged.update!(title: { 'en' => 'Fahrgast <b>stimme</b>', 'de' => 'Fahrgast <b>stimme</b>' })
        unsubscribe

        expect(response.body).to include('Fahrgast &lt;b&gt;stimme&lt;/b&gt;')
      end

      it 'puts the user back on the recipient list when following again' do
        unsubscribe
        follow(flagged)
        form = Decidim::Admin::SelectiveNewsletterForm.from_params(
          send_to_followers: true,
          participatory_space_types: [{ manifest_name: 'participatory_processes', ids: [flagged.id.to_s] }]
        ).with_context(current_organization: organization, current_user: user)

        expect(Decidim::Admin::NewsletterRecipients.for(form)).to include(user)
      end
    end

    context 'when following without the opt-in' do
      before do
        user.update!(newsletter_notifications_at: nil)
        follow(flagged)
      end

      it 'removes the follow' do
        unsubscribe
        expect(followed_processes).to be_empty
      end
    end

    shared_examples "Decidim's default unsubscribe" do
      it 'removes the opt-in and keeps the follows' do
        unsubscribe

        expect(user.reload.newsletter_notifications_at).to be_nil
        expect(followed_processes).to contain_exactly(*expected_follows)
      end
    end

    context 'when following none of the targeted processes with the setting' do
      before { follow(unrelated) }

      let(:expected_follows) { [unrelated] }

      it_behaves_like "Decidim's default unsubscribe"
    end

    context 'with a general newsletter' do
      before { follow(flagged) }

      let(:stored_process_ids) { [] }
      let(:expected_follows) { [flagged] }

      it_behaves_like "Decidim's default unsubscribe"
    end

    context 'with a token from before the deployment (no newsletter id)' do
      subject(:unsubscribe) { get '/newsletters/unsubscribe', params: { u: token(newsletter_id: nil) } }

      before { follow(flagged) }

      let(:expected_follows) { [flagged] }

      it_behaves_like "Decidim's default unsubscribe"
    end

    context 'with an expired token' do
      subject(:unsubscribe) { get '/newsletters/unsubscribe', params: { u: token(sent_at: 16.days.ago) } }

      before { follow(flagged) }

      it 'changes nothing' do
        unsubscribe

        expect(user.reload.newsletter_notifications_at).to be_present
        expect(followed_processes).to contain_exactly(flagged)
      end
    end

    context 'with a newsletter of another organization' do
      let(:newsletter) do
        create(:newsletter, :sent, extended_data: { 'follow_counts_as_newsletter_opt_in_process_ids' => [flagged.id] })
      end

      before { follow(flagged) }

      let(:expected_follows) { [flagged] }

      it_behaves_like "Decidim's default unsubscribe"
    end
  end
end
