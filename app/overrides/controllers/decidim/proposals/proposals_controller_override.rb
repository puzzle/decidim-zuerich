# frozen_string_literal: true

# Override last checked at: 16.03.2026
Decidim::Proposals::ProposalsController.class_eval do
  private

  def default_view_mode
    @default_view_mode ||=
      if current_component.settings.default_view_mode == 'automatic'
        # Original Decidim behaviour
        current_component.settings.attachments_allowed? ? 'grid' : 'list'
      else
        current_component.settings.default_view_mode
      end
  end
end
