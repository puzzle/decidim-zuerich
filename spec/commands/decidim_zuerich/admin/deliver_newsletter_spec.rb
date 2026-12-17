# frozen_string_literal: true

require 'rails_helper'

# #634: the targeted processes whose followers skip the opt-in are taken with the recipients and
# passed to the job, which stores them (see spec/jobs/decidim_zuerich/admin/newsletter_job_spec.rb).
# A setting changed while the job waits in the queue does not change them.
RSpec.describe Decidim::Admin::DeliverNewsletter do
  let(:organization) { create(:organization) }
  let(:admin) { create(:user, :admin, :confirmed, organization:) }
  let(:newsletter) { create(:newsletter, organization:, author: admin) }
  let!(:flagged) { create(:participatory_process, organization:, follow_counts_as_newsletter_opt_in: true) }
  let!(:unflagged) { create(:participatory_process, organization:) }
  let(:send_to) { { send_to_followers: true } }
  let(:process_ids) { [flagged.id, unflagged.id] }
  let(:form) do
    Decidim::Admin::SelectiveNewsletterForm.from_params(
      **send_to, participatory_space_types: [{ manifest_name: 'participatory_processes', ids: process_ids.map(&:to_s) }]
    ).with_context(current_organization: organization, current_user: admin)
  end

  before { create(:follow, followable: flagged, user: create(:user, :confirmed, organization:)) }

  def passed_process_ids
    passed = nil
    allow(Decidim::Admin::NewsletterJob).to receive(:perform_later) do |_newsletter, data, _recipient_ids|
      passed = data['follow_counts_as_newsletter_opt_in_process_ids']
    end
    described_class.call(newsletter, form)
    passed
  end

  it 'passes only the targeted processes with the setting' do
    expect(passed_process_ids).to eq([flagged.id])
  end

  context "when targeting 'all' processes" do
    let(:process_ids) { ['all'] }

    before { create(:participatory_process, follow_counts_as_newsletter_opt_in: true) }

    it 'passes only the processes of this organization' do
      expect(passed_process_ids).to eq([flagged.id])
    end
  end

  context 'when sending to all users' do
    let(:send_to) { { send_to_all_users: true } }

    before { create(:user, :confirmed, organization:, newsletter_notifications_at: Time.current) }

    it { expect(passed_process_ids).to eq([]) }
  end
end
