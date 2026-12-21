# frozen_string_literal: true

require 'rails_helper'
require 'zip'
require 'decidim/dev'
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
      allow(Decidim::Exporters::FormPDF).to receive(:new).and_raise(RuntimeError, 'PDF export failed')

      expect(attached_file(mail)).to end_with('.csv')
    end
  end

  describe 'notification to the survey admins' do
    let(:session_token) { "session-token-#{user.id}" }
    let(:question) { create(:questionnaire_question, questionnaire:) }
    let(:response_params) { { 'body' => 'My response', 'question_id' => question.id } }

    # Delivering runs premailer, which would fetch the (stubbed) Shakapacker CSS over HTTP.
    before { allow(Premailer::Rails::CSSLoaders::NetworkLoader).to receive(:load).and_return('') }

    def respond!
      form = Decidim::Forms::QuestionnaireForm.from_params(
        'responses' => [response_params], 'tos_agreement' => '1'
      ).with_context(current_organization: organization, current_user: user, session_token:, ip_hash: nil)

      perform_enqueued_jobs { Decidim::Forms::ResponseQuestionnaire.call(form, questionnaire) }
    end

    # Decidim's own subscriber also mails the participant a confirmation for the same event.
    def admin_mails
      ActionMailer::Base.deliveries.reject { |mail| mail.to == [user.email] }
    end

    it 'is sent to notified_email when a survey is responded' do
      component.update!(settings: { notified_email: 'admin@example.org' })

      expect { respond! }.to change { admin_mails.count }.by(1)

      mail = admin_mails.last
      expect(mail.to).to eq(['admin@example.org'])
      # Decoded: the encoded body wraps long lines (quoted-printable), splitting the URL
      path = "/surveys/#{survey.id}/responses/#{session_token}"
      expect([mail.text_part, mail.html_part].map(&:decoded)).to all(include(path))
    end

    it 'is not sent without notified_email' do
      expect { respond! }.not_to(change { admin_mails.count })
    end

    context 'when the responses are rolled back' do
      # An invalid attachment makes the command roll back its responses, yet it still publishes :after.
      let(:question) { create(:questionnaire_question, questionnaire:, question_type: :files) }
      let(:invalid_file) do
        file = Decidim::Dev.asset('invalid_extension.log')
        ActiveStorage::Blob.create_and_upload!(io: File.open(file), filename: 'invalid_extension.log',
                                               content_type: 'text/plain')
      end
      let(:response_params) do
        { 'question_id' => question.id, 'add_attachments' => [{ title: 'Log', file: invalid_file.signed_id }] }
      end

      it 'is not sent' do
        component.update!(settings: { notified_email: 'admin@example.org' })

        expect { respond! }.not_to(change { admin_mails.count })
        expect(Decidim::Forms::Response.where(questionnaire:)).to be_empty
      end
    end
  end
end
