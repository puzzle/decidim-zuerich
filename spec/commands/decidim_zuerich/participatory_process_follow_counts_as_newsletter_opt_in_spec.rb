# frozen_string_literal: true

require 'rails_helper'

# #634: process setting, see app/overrides/{forms,commands}/decidim/participatory_processes/admin
RSpec.describe 'Participatory process setting follow_counts_as_newsletter_opt_in' do
  let(:organization) { create(:organization) }
  let(:user) { create(:user, :confirmed, organization:) }
  let(:form_class) { Decidim::ParticipatoryProcesses::Admin::ParticipatoryProcessForm }
  let(:context) { { current_organization: organization, current_user: user } }
  let(:text) { { 'en' => 'Fahrgaststimme', 'de' => 'Fahrgaststimme' } }
  let(:params) do
    { participatory_process: { title: text, subtitle: text, description: text, short_description: text,
                               slug: 'fahrgaststimme', weight: 0, follow_counts_as_newsletter_opt_in: } }
  end

  it 'is off by default' do
    expect(form_class.new.follow_counts_as_newsletter_opt_in).to be(false)
    expect(create(:participatory_process, organization:).follow_counts_as_newsletter_opt_in).to be(false)
  end

  context 'when creating a process with the setting checked' do
    let(:follow_counts_as_newsletter_opt_in) { '1' }

    it 'persists it and prefills it on edit' do
      form = form_class.from_params(params).with_context(context)
      expect { Decidim::ParticipatoryProcesses::Admin::CreateParticipatoryProcess.call(form) }
        .to change(Decidim::ParticipatoryProcess, :count).by(1)

      process = Decidim::ParticipatoryProcess.last
      expect(process.follow_counts_as_newsletter_opt_in).to be(true)
      expect(form_class.from_model(process).follow_counts_as_newsletter_opt_in).to be(true)
    end
  end

  context 'when updating a process' do
    let(:process) { create(:participatory_process, organization:, follow_counts_as_newsletter_opt_in: true) }

    it 'persists an unchecked box' do
      form = form_class.from_model(process).with_context(context.merge(process_id: process.id))
      form.follow_counts_as_newsletter_opt_in = false

      Decidim::ParticipatoryProcesses::Admin::UpdateParticipatoryProcess.call(form, process)

      expect(process.reload.follow_counts_as_newsletter_opt_in).to be(false)
    end
  end
end
