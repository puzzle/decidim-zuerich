# frozen_string_literal: true

require 'rails_helper'

# #634: the job stores the processes DecidimZuerich::Admin::DeliverNewsletter took with the recipients.
RSpec.describe Decidim::Admin::NewsletterJob do
  let(:newsletter) { create(:newsletter) }
  let(:stored) { newsletter.reload.extended_data['follow_counts_as_newsletter_opt_in_process_ids'] }

  it 'stores the processes passed by the delivery' do
    described_class.perform_now(newsletter, { 'send_to_followers' => true,
                                              'follow_counts_as_newsletter_opt_in_process_ids' => [7] }, [])

    expect(stored).to eq([7])
    expect(newsletter.extended_data['send_to_followers']).to be(true)
  end

  it 'stores none for a job enqueued before #634' do
    described_class.perform_now(newsletter, { 'send_to_followers' => true }, [])

    expect(stored).to eq([])
  end
end
