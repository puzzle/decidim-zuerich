# frozen_string_literal: true

require 'rails_helper'
require 'decidim/system/test/factories'

# decidim_awesome's system_login must not log an org admin into /system (link_admin_to_system_admins is :disabled).
RSpec.describe 'decidim_awesome system login' do
  let(:organization) { create(:organization, available_locales: %w[de], default_locale: 'de') }
  let(:admin) { create(:user, organization:, locale: 'de') }

  before do
    # update_columns: the :admin/:confirmed traits re-index the user and trip SearchableResource uniqueness here
    admin.update_columns(admin: true, confirmed_at: Time.current, admin_terms_accepted_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
    password = 'Xq7!vLp2#rT9wZk4'
    create(:admin, email: admin.email, password:, password_confirmation: password)
    host! organization.host
    login_as admin, scope: :user
  end

  it 'does not sign an org admin into /system' do
    post '/admin/decidim_awesome/maintenance/checks'
    expect(response).to have_http_status(:not_found)

    get '/system'
    expect(response).to have_http_status(:redirect)
  end
end
