# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Newsletter unsubscribe' do
  let(:organization) { create(:organization) }
  let(:user) { create(:user, :confirmed, organization:, newsletter_notifications_at: Time.current) }
  let(:newsletter) { create(:newsletter, :sent, organization:) }

  before do
    https!
    host! organization.host
  end

  def token(user_id: user.id, sent_at: newsletter.sent_at)
    Decidim::NewsletterEncryptor.sent_at_encrypted(user_id, sent_at)
  end

  def text(key)
    I18n.t("decidim_zuerich.newsletters.unsubscribe_not_applied.#{key}", locale: :en, link: '')
  end

  shared_examples 'a page saying nothing changed' do |reason|
    it 'says why and that the settings are unchanged' do
      expect(response.body).to include(text(reason))
      expect(response.body).to include('Your settings were not changed')
      expect(response.body).not_to include('We have updated your subscription preferences')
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
      expect(form.at_css('button').text).to eq('Unsubscribe')
    end
  end

  describe 'POST /newsletters/unsubscribe (the button)' do
    it 'removes the opt-in' do
      post '/newsletters/unsubscribe', params: { u: token }

      expect(response).to have_http_status(:ok)
      expect(user.reload.newsletter_notifications_at).to be_nil
    end

    context 'when already unsubscribed' do
      before do
        user.update!(newsletter_notifications_at: nil)
        post '/newsletters/unsubscribe', params: { u: token }
      end

      it { expect(response).to have_http_status(:unprocessable_entity) }

      it_behaves_like 'a page saying nothing changed', :already_unsubscribed
    end

    context 'with a tampered token' do
      before { post '/newsletters/unsubscribe', params: { u: 'not-a-token' } }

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
end
