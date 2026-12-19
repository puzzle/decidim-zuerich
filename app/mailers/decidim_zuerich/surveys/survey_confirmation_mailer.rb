# frozen_string_literal: true

module DecidimZuerich
  module Surveys
    # Attaches the participant's responses as PDF, falling back to CSV when the
    # PDF generation (HexaPDF) fails, so the confirmation mail still goes out.
    module SurveyConfirmationMailer
      private

      def add_file_with_responses(responses)
        export_name = t('decidim.surveys.survey_confirmation_mailer.export_name')
        export_data = export_file(responses, Decidim::Forms::UserResponsesSerializer)

        filename = export_data.filename(export_name)
        filename_without_extension = export_data.filename(export_name, extension: false)

        attachments["#{filename_without_extension}.zip"] =
          ::Decidim::FileZipper.new(filename, export_data.read).zip
      end

      def export_file(responses, serializer)
        Decidim::Exporters::FormPDF.new(responses, serializer).export
      rescue StandardError => e
        Rails.logger.warn("Survey confirmation PDF failed, attaching CSV: #{e.class}: #{e.message}")
        Decidim::Exporters::CSV.new(responses, serializer).export
      end
    end
  end
end
