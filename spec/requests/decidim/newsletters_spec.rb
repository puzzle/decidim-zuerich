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

  def unsubscribe_with(token)
    post '/newsletters/unsubscribe', params: { u: token }
  end

  describe 'GET /newsletters/:id' do
    def token_in_page
      login_as user, scope: :user
      get "/newsletters/#{newsletter.id}"
      Decidim::NewsletterEncryptor.sent_at_decrypted(CGI.unescape(response.body[/unsubscribe\?u=([^"&]+)/, 1]))
    end

    it 'puts the newsletter id into the token of followers of a targeted process with the setting' do
      follow(flagged)

      expect(token_in_page).to eq("#{user.id}-#{newsletter.sent_at.to_i}-#{newsletter.id}")
    end

    it 'keeps the default token for everybody else' do
      follow(unrelated)

      expect(token_in_page).to eq("#{user.id}-#{newsletter.sent_at.to_i}")
    end

    it 'shows no unsubscribe link to anonymous visitors' do
      get "/newsletters/#{newsletter.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('unsubscribe?u=')
    end
  end

  describe 'GET /newsletters/unsubscribe with a token carrying the newsletter id (opening the link)' do
    it 'names the processes the button unfollows and changes nothing' do
      flagged.update!(title: { 'en' => 'Fahrgaststimme' })
      follow(flagged, unrelated)
      get '/newsletters/unsubscribe', params: { u: token }

      question = I18n.t('decidim_zuerich.newsletters.unsubscribe_confirm.unfollow_question', locale: :en)
      expect(response.body).to include(question)
      expect(response.body).to include('Fahrgaststimme')
      expect(response.body).to include('Stop following')
      expect(followed_processes).to contain_exactly(flagged, unrelated)
    end

    it 'says so when there is nothing left to unfollow' do
      get '/newsletters/unsubscribe', params: { u: token }

      already_unfollowed = I18n.t('decidim_zuerich.newsletters.unsubscribe_follows.already_unfollowed', locale: :en)
      expect(response.body).to include(already_unfollowed)
      expect(response.body).not_to include('Stop following')
    end
  end

  describe 'POST /newsletters/unsubscribe with a token carrying the newsletter id' do
    context 'when following targeted processes with the setting' do
      before { follow(flagged, other_flagged, unrelated) }

      it 'removes those follows and keeps the opt-in' do
        expect { unsubscribe_with(token) }.to change { flagged.reload.follows_count }.by(-1)

        expect(followed_processes).to contain_exactly(unrelated)
        expect(user.reload.newsletter_notifications_at).to be_present
        expect(response).to have_http_status(:ok)
      end

      it 'keeps the opt-in when the link is opened again' do
        2.times { unsubscribe_with(token) }

        expect(user.reload.newsletter_notifications_at).to be_present
        expect(followed_processes).to contain_exactly(unrelated)
        already_unfollowed = I18n.t('decidim_zuerich.newsletters.unsubscribe_follows.already_unfollowed', locale: :en)
        expect(response.body).to include(already_unfollowed)
      end

      it 'names the processes, escaped' do
        flagged.update!(title: { 'en' => 'Fahrgast <b>stimme</b>', 'de' => 'Fahrgast <b>stimme</b>' })
        unsubscribe_with(token)

        expect(response.body).to include('Fahrgast &lt;b&gt;stimme&lt;/b&gt;')
      end

      it 'puts the user back on the recipient list when following again' do
        unsubscribe_with(token)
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
        unsubscribe_with(token)

        expect(followed_processes).to be_empty
        expect(response).to have_http_status(:ok)
      end
    end

    context 'with a newsletter of another organization' do
      let(:foreign_process) { create(:participatory_process, follow_counts_as_newsletter_opt_in: true) }
      let(:newsletter) do
        extended_data = { 'follow_counts_as_newsletter_opt_in_process_ids' => [foreign_process.id] }
        create(:newsletter, :sent, organization: foreign_process.organization, extended_data:)
      end

      before { follow(foreign_process) }

      it 'changes nothing' do
        unsubscribe_with(token)

        expect(user.reload.newsletter_notifications_at).to be_present
        expect(followed_processes).to contain_exactly(foreign_process)
      end
    end

    context 'with an expired token' do
      before { follow(flagged) }

      it 'changes nothing' do
        unsubscribe_with(token(sent_at: 16.days.ago))

        expect(user.reload.newsletter_notifications_at).to be_present
        expect(followed_processes).to contain_exactly(flagged)
      end
    end
  end

  describe 'POST /newsletters/unsubscribe with a token without newsletter id' do
    # Recipients who did not follow a targeted process with the setting, general newsletters,
    # and links sent before #634.
    before { follow(flagged, unrelated) }

    it "keeps Decidim's default: removes the opt-in and keeps the follows" do
      unsubscribe_with(token(newsletter_id: nil))

      expect(user.reload.newsletter_notifications_at).to be_nil
      expect(followed_processes).to contain_exactly(flagged, unrelated)
    end

    it 'lists the followed processes with the setting whose newsletters keep coming' do
      flagged.update!(title: { 'en' => 'Fahrgaststimme' })
      unrelated.update!(title: { 'en' => 'Velostadt' })
      unsubscribe_with(token(newsletter_id: nil))

      still_followed = I18n.t('decidim_zuerich.newsletters.unsubscribe_keeps_follows.still_followed', locale: :en)
      expect(response.body).to include(still_followed)
      expect(response.body).to include('Fahrgaststimme')
      expect(response.body).not_to include('Velostadt')
      expect(response.body).not_to include('you will no longer receive newsletters')
    end

    context 'when following no process with the setting' do
      before { Decidim::Follow.where(user:, followable: flagged).destroy_all }

      it "shows Decidim's page" do
        unsubscribe_with(token(newsletter_id: nil))

        expect(response.body).to include('you will no longer receive newsletters')
      end
    end
  end
end
