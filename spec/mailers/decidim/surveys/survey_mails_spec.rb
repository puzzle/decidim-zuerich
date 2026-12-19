# frozen_string_literal: true

require 'rails_helper'
require 'zip'
require 'decidim/forms/test/factories'
require 'decidim/surveys/test/factories'

RSpec.describe 'Survey mails' do
  let(:organization) { create(:organization) }
  let(:component) { create(:surveys_component, participatory_space: create(:participatory_process, organization:)) }
  let(:survey) { create(:survey, component:) }
  let(:questionnaire) { survey.questionnaire }
  let(:user) { create(:user, :confirmed, organization:) }
  let(:responses) do
    create_list(:questionnaire_question, 2, questionnaire:).map do |question|
      create(:response, question:, questionnaire:, user:)
    end
  end

  def attached_file(mail)
    Zip::InputStream.open(StringIO.new(mail.attachments.first.body.decoded)) { |io| io.get_next_entry.name }
  end

  describe 'confirmation to the participant' do
    let(:mail) { Decidim::Surveys::SurveyConfirmationMailer.confirmation(user, questionnaire, [responses]) }

    it 'attaches the responses as PDF' do
      expect(attached_file(mail)).to end_with('.pdf')
    end

    it 'attaches the responses as CSV when the PDF fails' do
      allow(Decidim::Exporters::FormPDF).to receive(:new).and_raise(RuntimeError, 'wkhtmltopdf')

      expect(attached_file(mail)).to end_with('.csv')
    end
  end

  describe 'notification to the survey admins' do
    # Delivering runs premailer, which would fetch the (stubbed) Shakapacker CSS over HTTP.
    before { allow(Premailer::Rails::CSSLoaders::NetworkLoader).to receive(:load).and_return('') }

    # Published the way Decidim::Command does it.
    def respond!
      ActiveSupport::Notifications.publish(
        'decidim.forms.response_questionnaire:after',
        resource: questionnaire,
        extra: { session_token: responses.first.session_token, questionnaire:, event_author: user }
      )
    end

    it 'is sent to notified_email when a survey is responded' do
      component.update!(settings: { notified_email: 'admin@example.org' })

      expect { respond! }.to change(ActionMailer::Base.deliveries, :count).by(1)

      mail = ActionMailer::Base.deliveries.last
      expect(mail.to).to eq(['admin@example.org'])
      # Decoded: the encoded body wraps long lines (quoted-printable), splitting the URL
      path = "/surveys/#{survey.id}/responses/#{responses.first.session_token}"
      expect([mail.text_part, mail.html_part].map(&:decoded)).to all(include(path))
    end

    it 'is not sent without notified_email' do
      expect { respond! }.not_to change(ActionMailer::Base.deliveries, :count)
    end
  end
end
