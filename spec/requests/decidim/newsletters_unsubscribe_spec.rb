# frozen_string_literal: true

require 'rails_helper'

# Unsubscribe links (asking first, links that cannot work) and #634: newsletter id in the
# web view token, and unsubscribe removing follows of the targeted processes with
# follow_counts_as_newsletter_opt_in.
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
  let(:newsletter_token) { token(newsletter_id: newsletter.id) }

  before do
    https!
    host! organization.host
  end

  # Without newsletter id: the default token (and every token from before #634).
  def token(user_id: user.id, sent_at: newsletter.sent_at, newsletter_id: nil)
    Decidim::NewsletterEncryptor.sent_at_encrypted(user_id, sent_at, newsletter_id)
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

  def zuerich_text(key, **)
    I18n.t("decidim_zuerich.newsletters.#{key}", locale: :en, **)
  end

  def unsubscribed_text
    organization_name = translated(organization.name, locale: :en)
    ERB::Util.html_escape(
      I18n.t('decidim.newsletters.unsubscribe.subscription_preferences', locale: :en, organization_name:)
    )
  end

  def success_flash
    I18n.t('decidim.newsletters.unsubscribe.success', locale: :en)
  end

  shared_examples 'a page saying nothing changed' do |reason|
    it 'says why and that the settings are unchanged' do
      expect(response.body).to include(zuerich_text("unsubscribe_not_applied.#{reason}"))
      expect(response.body).to include('Your settings were not changed')
      expect(response.body).not_to include(unsubscribed_text)
    end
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

  describe 'GET /newsletters/unsubscribe (opening the link)' do
    let(:link_token) { token }

    before { get '/newsletters/unsubscribe', params: { u: link_token } }

    it 'asks and changes nothing' do
      expect(response).to have_http_status(:ok)
      expect(user.reload.newsletter_notifications_at).to be_present

      form = Nokogiri::HTML(response.body).at_css('form[action="/newsletters/unsubscribe"][method="post"]')
      expect(form.at_css('input[name="u"]')['value']).to eq(link_token)
      expect(form.at_css('button').text).to eq(zuerich_text('unsubscribe_confirm.confirm'))
    end
  end

  describe 'GET /newsletters/unsubscribe with a token carrying the newsletter id (opening the link)' do
    it 'names the processes the button unfollows and changes nothing' do
      flagged.update!(title: { 'en' => 'Fahrgaststimme' })
      follow(flagged, unrelated)
      get '/newsletters/unsubscribe', params: { u: newsletter_token }

      expect(response.body).to include(zuerich_text('unsubscribe_confirm.unfollow_question', count: 1))
      expect(response.body).to include('Fahrgaststimme')
      expect(response.body).to include(zuerich_text('unsubscribe_confirm.unfollow'))
      expect(followed_processes).to contain_exactly(flagged, unrelated)
    end

    it 'says so when there is nothing left to unfollow' do
      get '/newsletters/unsubscribe', params: { u: newsletter_token }

      expect(response.body).to include(zuerich_text('unsubscribe_follows.already_unfollowed'))
      expect(response.body).not_to include(zuerich_text('unsubscribe_confirm.unfollow'))
    end
  end

  # HEAD runs the GET route (Rails restores the HEAD method after routing) and skips the CSRF check.
  describe 'HEAD /newsletters/unsubscribe (link scanners)' do
    before { follow(flagged, unrelated) }

    {
      'with a token carrying the newsletter id' => -> { newsletter_token },
      'with a token without newsletter id' => -> { token }
    }.each do |description, link_token|
      it "changes nothing #{description}" do
        head '/newsletters/unsubscribe', params: { u: instance_exec(&link_token) }

        expect(user.reload.newsletter_notifications_at).to be_present
        expect(followed_processes).to contain_exactly(flagged, unrelated)
      end
    end
  end

  describe 'POST /newsletters/unsubscribe (the button)' do
    it 'removes the opt-in' do
      unsubscribe_with(token)

      expect(response).to have_http_status(:ok)
      expect(user.reload.newsletter_notifications_at).to be_nil
    end

    context 'when already unsubscribed' do
      before do
        user.update!(newsletter_notifications_at: nil)
        unsubscribe_with(token)
      end

      it { expect(response).to have_http_status(:unprocessable_entity) }

      it_behaves_like 'a page saying nothing changed', :already_unsubscribed

      it 'shows no error alert next to it' do
        expect(response.body).not_to include(I18n.t('decidim.newsletters.unsubscribe.error', locale: :en))
      end
    end

    context 'with a tampered token' do
      before { unsubscribe_with('not-a-token') }

      it_behaves_like 'a page saying nothing changed', :invalid
    end
  end

  describe 'GET /newsletters/unsubscribe with a link that cannot work' do
    context 'with an expired token' do
      before { get '/newsletters/unsubscribe', params: { u: token(sent_at: 16.days.ago) } }

      it { expect(user.reload.newsletter_notifications_at).to be_present }

      it_behaves_like 'a page saying nothing changed', :expired
    end

    {
      'without a token' => -> {},
      'with a tampered token' => -> { 'not-a-token' },
      'with a token of an unknown user' => -> { token(user_id: 0) }
    }.each do |description, link_token|
      context description do
        before { get '/newsletters/unsubscribe', params: { u: instance_exec(&link_token) }.compact }

        it { expect(response).to have_http_status(:unprocessable_entity) }

        it_behaves_like 'a page saying nothing changed', :invalid
      end
    end

    context 'with a token of a user of another organization' do
      let(:other_user) { create(:user, :confirmed, newsletter_notifications_at: Time.current) }

      before { get '/newsletters/unsubscribe', params: { u: token(user_id: other_user.id) } }

      it { expect(other_user.reload.newsletter_notifications_at).to be_present }

      it_behaves_like 'a page saying nothing changed', :invalid
    end
  end

  describe 'POST /newsletters/unsubscribe with a token carrying the newsletter id' do
    context 'when following targeted processes with the setting' do
      before { follow(flagged, other_flagged, unrelated) }

      it 'removes those follows and keeps the opt-in' do
        expect { unsubscribe_with(newsletter_token) }.to change { flagged.reload.follows_count }.by(-1)

        expect(followed_processes).to contain_exactly(unrelated)
        expect(user.reload.newsletter_notifications_at).to be_present
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(success_flash)
      end

      it 'keeps the opt-in when the link is opened again, without claiming success' do
        2.times { unsubscribe_with(newsletter_token) }

        expect(user.reload.newsletter_notifications_at).to be_present
        expect(followed_processes).to contain_exactly(unrelated)
        expect(response.body).to include(zuerich_text('unsubscribe_follows.already_unfollowed'))
        expect(response.body).not_to include(success_flash)
      end

      it 'names the processes, escaped' do
        flagged.update!(title: { 'en' => 'Fahrgast <b>stimme</b>', 'de' => 'Fahrgast <b>stimme</b>' })
        unsubscribe_with(newsletter_token)

        expect(response.body).to include('Fahrgast &lt;b&gt;stimme&lt;/b&gt;')
      end
    end

    context 'when following a process with the setting the newsletter was not sent for' do
      let(:not_targeted) { create(:participatory_process, organization:, follow_counts_as_newsletter_opt_in: true) }

      before { follow(flagged, not_targeted) }

      it 'keeps that follow' do
        unsubscribe_with(newsletter_token)

        expect(followed_processes).to contain_exactly(not_targeted)
      end
    end

    context 'when following without the opt-in' do
      before do
        user.update!(newsletter_notifications_at: nil)
        follow(flagged)
      end

      it 'removes the follow' do
        unsubscribe_with(newsletter_token)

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
        unsubscribe_with(newsletter_token)

        expect(user.reload.newsletter_notifications_at).to be_present
        expect(followed_processes).to contain_exactly(foreign_process)
      end
    end

    context 'with an expired token' do
      before { follow(flagged) }

      it 'changes nothing' do
        unsubscribe_with(token(sent_at: 16.days.ago, newsletter_id: newsletter.id))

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
      unsubscribe_with(token)

      expect(user.reload.newsletter_notifications_at).to be_nil
      expect(followed_processes).to contain_exactly(flagged, unrelated)
    end

    it 'lists the followed processes with the setting whose newsletters keep coming' do
      flagged.update!(title: { 'en' => 'Fahrgaststimme' })
      unrelated.update!(title: { 'en' => 'Velostadt' })
      unsubscribe_with(token)

      expect(response.body).to include(zuerich_text('unsubscribe_keeps_follows.still_followed', count: 1))
      expect(response.body).to include('Fahrgaststimme')
      expect(response.body).not_to include('Velostadt')
      expect(response.body).not_to include(unsubscribed_text)
    end

    context 'when following no process with the setting' do
      before { Decidim::Follow.where(user:, followable: flagged).destroy_all }

      it "shows Decidim's page" do
        unsubscribe_with(token)

        expect(response.body).to include(unsubscribed_text)
      end
    end
  end
end
