# frozen_string_literal: true

# Survey admins can set an address (notified_email) that is mailed whenever a survey is responded.

component = Decidim.find_component_manifest(:surveys)
component.settings(:global) do |settings|
  settings.attribute :notified_email, type: :string
end

# Subscribed once at boot (not in to_prepare, which would add a subscriber per code reload).
ActiveSupport::Notifications.subscribe('decidim.forms.response_questionnaire:after') do |_event_name, data|
  survey = data[:resource].questionnaire_for
  next unless survey.instance_of?(Decidim::Surveys::Survey)

  email = survey.component.settings.notified_email
  next if email.blank?

  # The command publishes :after even when it rolled the responses back (e.g. invalid attachments).
  session_token = data[:extra][:session_token]
  next unless Decidim::Forms::Response.exists?(questionnaire: data[:resource], session_token:)

  # Later: subscribers run synchronously inside the request, an SMTP error would fail the participant's submission.
  DecidimZuerich::Surveys::SurveyAnsweredMailer.answered(email, survey, session_token).deliver_later
end
