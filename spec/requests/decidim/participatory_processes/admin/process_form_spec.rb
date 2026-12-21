# frozen_string_literal: true

require 'rails_helper'

# #634: the Deface override adds the checkbox. Deface only logs a selector that no longer matches
# (e.g. after a Decidim upgrade); without the checkbox every save would turn the setting off.
RSpec.describe 'Participatory process admin form' do
  # The admin form has translated fields for the app's locales only
  let(:organization) { create(:organization, available_locales: Decidim.available_locales, default_locale: :en) }
  let(:admin) { create(:user, :admin, :confirmed, :admin_terms_accepted, organization:) }
  let(:process) { create(:participatory_process, organization:, follow_counts_as_newsletter_opt_in: true) }

  before do
    https!
    host! organization.host
    login_as admin, scope: :user
  end

  it 'has the newsletter opt-in checkbox, checked for a process with the setting' do
    get "/admin/participatory_processes/#{process.slug}/edit"

    expect(response).to have_http_status(:ok)
    checkbox = response.parsed_body
                       .at_css('input[type=checkbox][name="participatory_process[follow_counts_as_newsletter_opt_in]"]')
    expect(checkbox).to be_present
    expect(checkbox['checked']).to be_present
  end
end
