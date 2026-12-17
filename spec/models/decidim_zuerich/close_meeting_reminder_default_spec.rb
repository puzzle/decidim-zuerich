# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DecidimZuerich::CloseMeetingReminderDefault do
  let(:organization) { create(:organization) }

  def reminder(user)
    user.reload.notification_settings['close_meeting_reminder']
  end

  it 'switches the reminder off for a new organization admin' do
    expect(reminder(create(:user, :admin, :confirmed, organization:))).to eq('0')
  end

  it 'leaves other new users alone' do
    expect(reminder(create(:user, :confirmed, organization:))).to be_nil
  end

  it 'switches the reminder off when a user becomes a space admin' do
    user = create(:user, :confirmed, organization:)
    create(:participatory_process_user_role, user:, role: 'admin',
                                             participatory_process: create(:participatory_process, organization:))

    expect(reminder(user)).to eq('0')
  end

  it 'leaves other space roles alone' do
    user = create(:user, :confirmed, organization:)
    create(:participatory_process_user_role, user:, role: 'collaborator',
                                             participatory_process: create(:participatory_process, organization:))

    expect(reminder(user)).to be_nil
  end
end
