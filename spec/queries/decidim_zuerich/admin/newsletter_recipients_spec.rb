# frozen_string_literal: true

require 'rails_helper'
require 'decidim/proposals/test/factories'

# #634: followers of processes with follow_counts_as_newsletter_opt_in skip the newsletter opt-in.
RSpec.describe Decidim::Admin::NewsletterRecipients do
  subject(:recipients) { described_class.for(form) }

  let(:organization) { create(:organization) }
  let(:flagged) { create(:participatory_process, organization:, follow_counts_as_newsletter_opt_in: true) }
  let(:unflagged) { create(:participatory_process, organization:) }
  let(:process_ids) { [flagged.id] }
  let(:send_to) { { send_to_followers: true } }
  let(:form) do
    Decidim::Admin::SelectiveNewsletterForm.from_params(
      **send_to, participatory_space_types: [{ manifest_name: 'participatory_processes', ids: process_ids.map(&:to_s) }]
    ).with_context(current_organization: organization, current_user: create(:user, :confirmed, organization:))
  end

  def user(opt_in: false, **traits)
    create(:user, :confirmed, organization:, newsletter_notifications_at: (Time.current if opt_in), **traits)
  end

  def following(*processes, **)
    user(**).tap { |u| processes.each { create(:follow, followable: _1, user: u) } }
  end

  context 'with a process that has the setting' do
    let!(:without_opt_in) { following(flagged) }
    let!(:with_opt_in) { following(flagged, opt_in: true) }
    let!(:opted_in_non_follower) { user(opt_in: true) }

    it 'includes all its followers once, regardless of the opt-in' do
      expect(recipients.pluck(:id)).to contain_exactly(without_opt_in.id, with_opt_in.id)
    end

    it 'keeps excluding blocked, unconfirmed and deleted followers' do
      blocked = following(flagged, blocked: true)
      unconfirmed = following(flagged).tap { _1.update!(confirmed_at: nil) }
      deleted = following(flagged, deleted_at: Time.current)

      expect(recipients).not_to include(blocked, unconfirmed, deleted)
    end

    context 'when the follower unfollows' do
      before { Decidim::Follow.where(user: without_opt_in).destroy_all }

      it { is_expected.not_to include(without_opt_in) }

      it 'puts the user back on the recipient list when following again' do
        create(:follow, followable: flagged, user: without_opt_in)

        expect(recipients).to include(without_opt_in)
      end
    end
  end

  context 'when no follower has the opt-in' do
    let!(:follower) { following(flagged) }

    it 'still includes the followers of the process with the setting' do
      expect(recipients).to contain_exactly(follower)
    end
  end

  context 'with a process without the setting' do
    let(:process_ids) { [unflagged.id] }
    let!(:without_opt_in) { following(unflagged) }
    let!(:with_opt_in) { following(unflagged, opt_in: true) }

    it 'requires the opt-in as before' do
      expect(recipients).to contain_exactly(with_opt_in)
    end
  end

  context 'with several target processes' do
    let(:process_ids) { [flagged.id, unflagged.id] }
    let!(:flagged_follower) { following(flagged) }
    let!(:unflagged_follower) { following(unflagged) }
    let!(:unflagged_opted_in_follower) { following(unflagged, opt_in: true) }

    it 'skips the opt-in only for followers of processes with the setting' do
      expect(recipients).to contain_exactly(flagged_follower, unflagged_opted_in_follower)
    end

    context "when targeting 'all' processes" do
      let(:process_ids) { ['all'] }

      it 'applies the same rule' do
        expect(recipients).to contain_exactly(flagged_follower, unflagged_opted_in_follower)
      end
    end
  end

  context 'with an assembly targeted next to a process with the setting' do
    let(:assembly) { create(:assembly, organization:) }
    let(:form) do
      Decidim::Admin::SelectiveNewsletterForm.from_params(
        send_to_followers: true,
        participatory_space_types: [{ manifest_name: 'participatory_processes', ids: [flagged.id.to_s] },
                                    { manifest_name: 'assemblies', ids: [assembly.id.to_s] }]
      ).with_context(current_organization: organization, current_user: create(:user, :confirmed, organization:))
    end
    let!(:process_follower) { following(flagged) }
    let!(:assembly_follower) { following(assembly) }
    let!(:opted_in_assembly_follower) { following(assembly, opt_in: true) }

    it 'skips the opt-in only for the followers of the process' do
      expect(recipients).to contain_exactly(process_follower, opted_in_assembly_follower)
    end
  end

  context 'with a user following only a proposal of a process with the setting' do
    let(:proposal) { create(:proposal, component: create(:proposal_component, participatory_space: flagged)) }
    let!(:proposal_follower) { user.tap { create(:follow, followable: proposal, user: _1) } }

    it { is_expected.not_to include(proposal_follower) }
  end

  context 'when sending to private members of a process with the setting' do
    let(:send_to) { { send_to_private_members: true } }
    let!(:member) { private_member(flagged) }
    let!(:opted_in_member) { private_member(flagged, opt_in: true) }

    before { flagged.update!(private_space: true) }

    def private_member(space, **)
      user(**).tap { create(:participatory_space_private_user, user: _1, privatable_to: space) }
    end

    it 'requires the opt-in' do
      expect(recipients).to contain_exactly(opted_in_member)
    end

    context 'when also sending to followers' do
      let(:send_to) { { send_to_private_members: true, send_to_followers: true } }
      let!(:follower) { following(flagged) }

      it 'skips the opt-in for the followers only' do
        expect(recipients).to contain_exactly(follower, opted_in_member)
      end
    end
  end

  context 'when sending to verified users' do
    let(:send_to) { { send_to_verified_users: true, verification_types: ['dummy_authorization_handler'] } }
    let!(:follower) { verified(following(flagged)) }
    let!(:opted_in) { verified(user(opt_in: true)) }

    def verified(user)
      user.tap { create(:authorization, :granted, user: _1, name: 'dummy_authorization_handler') }
    end

    it 'requires the opt-in' do
      expect(recipients).to contain_exactly(opted_in)
    end
  end

  context 'when sending to all users' do
    let(:send_to) { { send_to_all_users: true } }
    let!(:follower) { following(flagged) }
    let!(:opted_in) { user(opt_in: true) }

    it 'requires the opt-in' do
      expect(recipients).to contain_exactly(opted_in)
    end
  end

  it 'exposes the targeted processes with the setting' do
    unflagged
    form.participatory_space_types.first.ids = %w[all]

    expect(described_class.new(form).opt_in_exempt_processes).to contain_exactly(flagged)
  end
end
