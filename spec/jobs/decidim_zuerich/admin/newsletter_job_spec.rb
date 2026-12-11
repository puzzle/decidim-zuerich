# frozen_string_literal: true

require 'rails_helper'

# #634: the targeted processes with follow_counts_as_newsletter_opt_in are stored at send time.
RSpec.describe Decidim::Admin::NewsletterJob do
  let(:organization) { create(:organization) }
  let(:newsletter) { create(:newsletter, organization:) }
  let!(:flagged) { create(:participatory_process, organization:, follow_counts_as_newsletter_opt_in: true) }
  let!(:unflagged) { create(:participatory_process, organization:) }
  let(:send_to) { { send_to_followers: true } }
  let(:process_ids) { [flagged.id, unflagged.id] }
  let(:form) do
    Decidim::Admin::SelectiveNewsletterForm.from_params(
      **send_to, participatory_space_types: [{ manifest_name: 'participatory_processes', ids: process_ids.map(&:to_s) }]
    ).with_context(current_organization: organization)
  end
  let(:stored) { newsletter.reload.extended_data['follow_counts_as_newsletter_opt_in_process_ids'] }

  before { described_class.perform_now(newsletter, form.as_json, []) }

  it 'stores only the targeted processes with the setting' do
    expect(stored).to eq([flagged.id])
    expect(newsletter.extended_data['send_to_followers']).to be(true)
  end

  context "when targeting 'all' processes" do
    let(:process_ids) { ['all'] }

    it { expect(stored).to eq([flagged.id]) }
  end

  context 'when sending to all users' do
    let(:send_to) { { send_to_all_users: true } }

    it { expect(stored).to eq([]) }
  end
end
