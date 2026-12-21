# frozen_string_literal: true

require 'rails_helper'
require 'digest'
require 'prism'

# Our app code that replaces or patches Decidim code, with MD5s of the Decidim code it depends on.
# A failure means that Decidim code changed, usually with a Decidim update: re-test our file, then
# update the MD5 (the failure shows the new value). Deface overrides: see deface_overrides_spec.rb.
#
# Every app file replacing a Decidim file (same path), every app/overrides/**/*_override.rb and every
# module in PREPENDS/INCLUDES (config/initializers/decidim_zuerich_customization.rb) needs an entry
# covering what it touches: the replaced file, or for Ruby code each Decidim method it (re)defines,
# its class, or the file defining it.
#
# our file => {
#   description: what our file changes and why (required),
#   tickets:     issue URLs where it's tracked, in this or another project's repo (optional),
#   targets: { the Decidim code it depends on, only this is checked (required):
#     files:   { 'path in a Decidim gem' => MD5 }, prefixed with the gem name if several gems have it
#              ('config/locales/en.yml' vs. 'decidim-core/config/locales/en.yml'),
#     classes: { 'Decidim::Class' => MD5 of the class body },
#     methods: { 'Decidim::Class#method' => MD5 of the method }
#   }
# }

DECIDIM_OVERRIDE_CHECKS = {
  'app/packs/src/decidim/decidim_application.js' => {
    description: 'Scrolls to the start of the new survey section on Continue/Back',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/636'],
    targets: {
      files: {
        'app/cells/decidim/forms/step_navigation/show.erb' => '35ab80211587992fd02051292145c299',
        'app/views/decidim/forms/questionnaires/_questionnaire.html.erb' => '6621c8c32547c17f21cb6ee0b9e19eba',
        'app/packs/src/decidim/controllers/toggle/controller.js' => 'ca0f2c3c2d08562f1d2355fc92266bea'
      }
    }
  },
  'app/packs/stylesheets/decidim/decidim_application.scss' => {
    description: 'Keeps the survey section start clear of the mobile sticky header',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/636'],
    targets: {
      files: {
        'app/views/decidim/forms/questionnaires/_questionnaire.html.erb' => '6621c8c32547c17f21cb6ee0b9e19eba',
        'app/packs/src/decidim/controllers/sticky_header/controller.js' => '81d609d25b8d44d6c08eb54ce0fc9931',
        'app/packs/stylesheets/decidim/_header.scss' => 'f6fae306f8dacb6c6fe9ad831756570b'
      }
    }
  },
  'app/views/decidim/admin/scope_types/index.html.erb' => {
    description: 'Empties the admin scope types page ("Temporally remove for testing", 2025-09); still pending',
    targets: {
      files: {
        'app/views/decidim/admin/scope_types/index.html.erb' => 'ab51f2c75e21229b34158f72f0644517'
      }
    }
  },
  'app/views/decidim/system/organizations/_smtp_settings.html.erb' => {
    description: 'Adds the tenant type select (Mitwirken / Meinquartier) to the system organization form',
    targets: {
      files: {
        'app/views/decidim/system/organizations/_smtp_settings.html.erb' => 'c787df3e25fd163446aafd9c7b932a96'
      }
    }
  },
  'app/packs/src/decidim/geocoding/provider/photon.js' => {
    description: 'Swaps Photon coordinates: Photon returns longitude first, Decidim expects latitude first',
    targets: {
      files: {
        'app/packs/src/decidim/geocoding/provider/photon.js' => '7a32057a493be733d0224bcb30016ed0'
      }
    }
  },
  'app/views/devise/mailer/confirmation_instructions.html.erb' => {
    description: 'Devise mail copied into the app so TermCustomizer can change its texts',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/319'],
    targets: {
      files: {
        'app/views/devise/mailer/confirmation_instructions.html.erb' => '17892d385f06877380f2f32cdd3f0635'
      }
    }
  },
  'app/views/devise/mailer/invitation_instructions.html.erb' => {
    description: 'Devise mail for TermCustomizer texts, with the organization name fixed',
    tickets: [
      'https://github.com/puzzle/decidim-zuerich/issues/319',
      'https://github.com/stadtluzern/decidim-ocl/issues/333'
    ],
    targets: {
      files: {
        'app/views/devise/mailer/invitation_instructions.html.erb' => 'b91d1abb95c177c7a1e589d3b219aed9'
      }
    }
  },
  'app/views/devise/mailer/invitation_instructions.text.erb' => {
    description: 'Devise mail for TermCustomizer texts, with the organization name fixed',
    tickets: [
      'https://github.com/puzzle/decidim-zuerich/issues/319',
      'https://github.com/stadtluzern/decidim-ocl/issues/333'
    ],
    targets: {
      files: {
        'app/views/devise/mailer/invitation_instructions.text.erb' => '9cead0ff427148d0b61717d471488116'
      }
    }
  },
  'app/views/devise/mailer/invite_admin.html.erb' => {
    description: 'Devise mail for TermCustomizer texts, with the organization name fixed',
    tickets: [
      'https://github.com/puzzle/decidim-zuerich/issues/319',
      'https://github.com/stadtluzern/decidim-ocl/issues/333'
    ],
    targets: {
      files: {
        'app/views/devise/mailer/invite_admin.html.erb' => '4b84f2d411ed8da3d31471e869161536'
      }
    }
  },
  'app/views/devise/mailer/invite_admin.text.erb' => {
    description: 'Devise mail for TermCustomizer texts, with the organization name fixed',
    tickets: [
      'https://github.com/puzzle/decidim-zuerich/issues/319',
      'https://github.com/stadtluzern/decidim-ocl/issues/333'
    ],
    targets: {
      files: {
        'app/views/devise/mailer/invite_admin.text.erb' => '3ae01561d9f2754604bb5fd39d32a50a'
      }
    }
  },
  'app/views/devise/mailer/invite_collaborator.html.erb' => {
    description: 'Devise mail for TermCustomizer texts, with the organization name fixed',
    tickets: [
      'https://github.com/puzzle/decidim-zuerich/issues/319',
      'https://github.com/stadtluzern/decidim-ocl/issues/333'
    ],
    targets: {
      files: {
        'app/views/devise/mailer/invite_collaborator.html.erb' => '4b84f2d411ed8da3d31471e869161536'
      }
    }
  },
  'app/views/devise/mailer/invite_collaborator.text.erb' => {
    description: 'Devise mail for TermCustomizer texts, with the organization name fixed',
    tickets: [
      'https://github.com/puzzle/decidim-zuerich/issues/319',
      'https://github.com/stadtluzern/decidim-ocl/issues/333'
    ],
    targets: {
      files: {
        'app/views/devise/mailer/invite_collaborator.text.erb' => '3ae01561d9f2754604bb5fd39d32a50a'
      }
    }
  },
  'app/views/devise/mailer/invite_private_user.html.erb' => {
    description: 'Devise mail for TermCustomizer texts, with the organization name fixed',
    tickets: [
      'https://github.com/puzzle/decidim-zuerich/issues/319',
      'https://github.com/stadtluzern/decidim-ocl/issues/333'
    ],
    targets: {
      files: {
        'app/views/devise/mailer/invite_private_user.html.erb' => 'f978eddb05fa55af2c33ce78c964a2bb'
      }
    }
  },
  'app/views/devise/mailer/invite_private_user.text.erb' => {
    description: 'Devise mail for TermCustomizer texts, with the organization name fixed',
    tickets: [
      'https://github.com/puzzle/decidim-zuerich/issues/319',
      'https://github.com/stadtluzern/decidim-ocl/issues/333'
    ],
    targets: {
      files: {
        'app/views/devise/mailer/invite_private_user.text.erb' => 'c8de91d2c1e9ddb69c2f8e3935aa41a5'
      }
    }
  },
  'app/views/devise/mailer/organization_admin_invitation_instructions.html.erb' => {
    description: 'Devise mail for TermCustomizer texts, with the organization name fixed',
    tickets: [
      'https://github.com/puzzle/decidim-zuerich/issues/319',
      'https://github.com/stadtluzern/decidim-ocl/issues/333'
    ],
    targets: {
      files: {
        'app/views/devise/mailer/organization_admin_invitation_instructions.html.erb' =>
          '33afd7cdd7b4d78f7d76964cd6b2b2a2'
      }
    }
  },
  'app/views/devise/mailer/organization_admin_invitation_instructions.text.erb' => {
    description: 'Devise mail for TermCustomizer texts, with the organization name fixed',
    tickets: [
      'https://github.com/puzzle/decidim-zuerich/issues/319',
      'https://github.com/stadtluzern/decidim-ocl/issues/333'
    ],
    targets: {
      files: {
        'app/views/devise/mailer/organization_admin_invitation_instructions.text.erb' =>
          '49615576f513b7632fb70a15d9458faa'
      }
    }
  },
  'app/views/devise/mailer/password_change.html.erb' => {
    description: 'Devise mail copied into the app so TermCustomizer can change its texts',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/319'],
    targets: {
      files: {
        'app/views/devise/mailer/password_change.html.erb' => '1c339299077b3764ca96bc8320d78175'
      }
    }
  },
  'app/views/devise/mailer/reset_password_instructions.html.erb' => {
    description: 'Devise mail copied into the app so TermCustomizer can change its texts',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/319'],
    targets: {
      files: {
        'app/views/devise/mailer/reset_password_instructions.html.erb' => '40e2a215f87b399286f9039be73af22c'
      }
    }
  },
  'app/views/devise/mailer/unlock_instructions.html.erb' => {
    description: 'Devise mail copied into the app so TermCustomizer can change its texts',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/319'],
    targets: {
      files: {
        'app/views/devise/mailer/unlock_instructions.html.erb' => 'f3ff9db265717af4079a62180652ce93'
      }
    }
  },
  'app/views/layouts/decidim/_mailer_logo.html.erb' => {
    description: 'Falls back to another logo URL when variant_url fails (S3 is on another domain)',
    targets: {
      files: {
        'app/views/layouts/decidim/_mailer_logo.html.erb' => '8c6978d195e708d7d85ccfe63b710fa8'
      }
    }
  },
  'app/overrides/cells/decidim/translation_bar_cell_override.rb' => {
    description: 'Shows the translation banner only outside the organization default locale',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/331'],
    targets: {
      methods: { 'Decidim::TranslationBarCell#renderable?' => '099e3c47938bde03a5635b7fadb41dcd' }
    }
  },
  'app/overrides/controllers/decidim/admin/officializations_controller_override.rb' => {
    description: 'Orders the admin participants list so pagination is stable',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/160'],
    targets: {
      methods: { 'Decidim::Admin::OfficializationsController#collection' => '6913fcf3ee000bece4e3e05ba09d53d0' }
    }
  },
  'app/overrides/controllers/decidim/proposals/proposals_controller_override.rb' => {
    description: 'Uses the component setting for the default proposals view mode (grid/list)',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/590'],
    targets: {
      methods: { 'Decidim::Proposals::ProposalsController#default_view_mode' => 'd7bc75715928f69333b07b0b974cbb0c' }
    }
  },
  'app/overrides/forms/decidim/system/update_organization_form_override.rb' => {
    description: 'Adds the tenant_type attribute to the system organization form',
    targets: {
      classes: { 'Decidim::System::UpdateOrganizationForm' => '2057b0e412c3b5cc1bca582b8ea2ed06' }
    }
  },
  'app/overrides/mailers/application_mailer_override.rb' => {
    description: 'Sets reply-to per tenant type (decidim_zuerich.reply_to translations)',
    tickets: [
      'https://github.com/puzzle/decidim-zuerich/issues/287',
      'https://github.com/puzzle/decidim-zuerich/issues/529'
    ],
    targets: {
      methods: { 'Decidim::ApplicationMailer#set_from' => 'adbeafe13e864733c3252b1616a6a161' }
    }
  },
  'app/overrides/commands/decidim/participatory_processes/admin/create_participatory_process_override.rb' => {
    description: 'Saves follow_counts_as_newsletter_opt_in when creating a process',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/634'],
    targets: {
      classes: {
        'Decidim::ParticipatoryProcesses::Admin::CreateParticipatoryProcess' => '1effa7fcfc85d27cf938121685d49728'
      },
      methods: { 'Decidim::Commands::ResourceHandler#form_attribute_values' => '0acaf0ef36c180cb67d77d0e44c88196' }
    }
  },
  'app/overrides/commands/decidim/participatory_processes/admin/update_participatory_process_override.rb' => {
    description: 'Saves follow_counts_as_newsletter_opt_in when updating a process',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/634'],
    targets: {
      classes: {
        'Decidim::ParticipatoryProcesses::Admin::UpdateParticipatoryProcess' => '61c1cfccfede0678a9dbe5171774fb50'
      },
      methods: { 'Decidim::Commands::ResourceHandler#form_attribute_values' => '0acaf0ef36c180cb67d77d0e44c88196' }
    }
  },
  'app/overrides/forms/decidim/participatory_processes/admin/participatory_process_form_override.rb' => {
    description: 'Adds the follow_counts_as_newsletter_opt_in setting to the admin process form',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/634'],
    targets: {
      classes: { 'Decidim::ParticipatoryProcesses::Admin::ParticipatoryProcessForm' => '5c80358e831636d49b31d3e52aa3969e' }
    }
  },
  'app/overrides/lib/decidim/newsletter_encryptor_override.rb' => {
    description: 'Adds the newsletter id to the unsubscribe token; the controller decrypts and splits it',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/634'],
    targets: {
      files: { 'decidim-core/lib/decidim/newsletter_encryptor.rb' => '9578d5d3216bcbe33922af967cb0d3f8' }
    }
  },
  'app/overrides/mailers/decidim/newsletter_mailer_override.rb' => {
    description: 'Prepended #mail swaps the unsubscribe token for one with the newsletter id before rendering',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/634'],
    targets: {
      methods: { 'Decidim::NewsletterMailer#newsletter' => '0c53359cddf65bd6c87d2fe65d12c292' }
    }
  },
  'app/overrides/models/decidim/newsletter_override.rb' => {
    description: "Adds the user's follows on the processes whose followers got the newsletter without opt-in",
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/634'],
    targets: {
      classes: { 'Decidim::Newsletter' => 'c641b20f5e6bdcec769831654e9f3af3' }
    }
  },
  'app/models/decidim_zuerich/geo/update_geo_index.rb' => {
    description: 'Removes destroyed records from the Geo index instead of crashing after commit',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/641'],
    targets: {
      files: { 'decidim-decidim_geo/lib/decidim/geo/update_geo_index.rb' => 'a6c70fd9c17929c59a3744f01fd0cbae' }
    }
  },
  'app/commands/decidim_zuerich/messaging/reply_to_conversation.rb' => {
    description: 'Notifies about every reply, not only the first unread message in a conversation',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/620'],
    targets: {
      methods: { 'Decidim::Messaging::ReplyToConversation#notify' => '9a0a3ef2bdec8e562ec57456350b953a' }
    }
  },
  'app/forms/decidim_zuerich/admin/attachment_form.rb' => {
    description: 'Validates the attachment link as URL only when a link is given, not for uploaded files',
    targets: {
      classes: { 'Decidim::Admin::AttachmentForm' => 'af189f74c849a5ba822094e719d1391b' }
    }
  },
  'app/helpers/decidim_zuerich/layout_helper.rb' => {
    description: 'Falls back to plain favicon variant URLs when variant_url fails (S3 is on another domain)',
    targets: {
      methods: {
        'Decidim::LayoutHelper#favicon' => '01cf3a17cc22cd3f00fb423fc0bcd2b8',
        'Decidim::LayoutHelper#apple_favicon' => '4932df30a2db6014f6d321fb98239867',
        'Decidim::LayoutHelper#legacy_favicon' => 'd2ed5734aba470f4c732bdaf36ec886e'
      }
    }
  },
  'app/models/decidim_zuerich/push_notification_message.rb' => {
    description: 'Falls back to a plain favicon variant URL when variant_url fails (S3 is on another domain)',
    targets: {
      methods: { 'Decidim::PushNotificationMessage#icon' => 'b38bd4b1586c61cf6533e6dcbdf0c208' }
    }
  },
  'app/presenters/decidim_zuerich/push_notification_presenter.rb' => {
    description: 'Falls back to a plain favicon variant URL when variant_url fails (S3 is on another domain)',
    targets: {
      methods: { 'Decidim::PushNotificationPresenter#icon' => 'e312c0770dc04a33d52b38de5cc6ac26' }
    }
  },
  'lib/decidim_zuerich/form_builder.rb' => {
    description: 'Lets form fields disable the client-side required validation with required: false',
    targets: {
      methods: { 'Decidim::FormBuilder#extract_validations' => '0e43a4174ee8d35e5033b0a3e0e453cf' }
    }
  },
  'lib/decidim_zuerich/upgrade/wysiwyg_migrator.rb' => {
    description: 'Fixes list conversion when migrating old WYSIWYG content',
    targets: {
      methods: { 'Decidim::Upgrade::WysiwygMigrator#convert_list' => '69cd79586b6501b585d03f29485a831e' }
    }
  },
  'app/mailers/decidim_zuerich/surveys/survey_confirmation_mailer.rb' => {
    description: 'Attaches the survey responses as CSV when the PDF export fails, so the mail still goes out',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/649'],
    targets: {
      methods: { 'Decidim::Surveys::SurveyConfirmationMailer#add_file_with_responses' => '99050ef8c26becad3283b450b2aafdff' }
    }
  },
  'app/models/decidim_zuerich/close_meeting_reminder_default.rb' => {
    description: 'Switches the close meeting reminder off for new admins; Decidim reminds admins unless it is "0"',
    targets: {
      methods: {
        'Decidim::Meetings::CloseMeetingReminderGenerator#send_reminders' => 'ab80930dd429c322d726b635c5daee70',
        'Decidim::Meetings::CloseMeetingReminderGenerator#space_admins' => 'ce748c17b7ae92a7659c538384bab689'
      }
    }
  },
  'app/controllers/decidim_zuerich/newsletters_controller.rb' => {
    description: 'Unsubscribe asks first (GET), handles bad links, and unfollows opt-in-exempt processes',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/634'],
    targets: {
      classes: { 'Decidim::NewslettersController' => 'b7bcab12cfc92b0fa172c854d0af3651' }
    }
  },
  'app/commands/decidim_zuerich/admin/deliver_newsletter.rb' => {
    description: 'Passes the opt-in-exempt processes, taken with the recipients, to the newsletter job',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/634'],
    targets: {
      methods: {
        'Decidim::Admin::DeliverNewsletter#send_newsletter!' => '2655bb068596475967cfb2e2b594b264',
        'Decidim::Admin::DeliverNewsletter#recipients' => '6be4cab4f86ad337ef32a742b929d2e0'
      }
    }
  },
  'app/jobs/decidim_zuerich/admin/newsletter_job.rb' => {
    description: 'Stores the opt-in-exempt processes on the newsletter when it is sent',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/634'],
    targets: {
      methods: { 'Decidim::Admin::NewsletterJob#extended_data' => '55866cd8c95e94656495d25a0b9c5545' }
    }
  },
  'app/queries/decidim_zuerich/admin/newsletter_recipients.rb' => {
    description: 'Followers of processes with follow_counts_as_newsletter_opt_in get its newsletters without opt-in',
    tickets: ['https://github.com/puzzle/decidim-zuerich/issues/634'],
    targets: {
      methods: {
        'Decidim::Admin::NewsletterRecipients#query' => '944df2ff3b7261eb7e12086712c49bdd',
        'Decidim::Admin::NewsletterRecipients#recipients_base_query' => '8126ca4fddd39c1fbe681e8aa5929da1',
        'Decidim::Admin::NewsletterRecipients#spaces' => 'f588a4385d4ac0f37dcd097db4f7979e'
      }
    }
  }
}.freeze

# Namespace for the checks' constants and helpers, so they don't land on Object.
module DecidimOverrideChecks # rubocop:disable Metrics/ModuleLength
  ENTRY_KEYS = %i[description tickets targets].freeze
  TARGET_KINDS = %i[files classes methods].freeze

  # Decidim files that exist to be replaced by the app; replacing them needs no entry
  EXTENSION_POINTS = %w[
    app/views/layouts/decidim/_head_extra.html.erb
    app/packs/src/decidim/decidim_application.js
    app/packs/stylesheets/decidim/decidim_application.scss
  ].freeze

  DECIDIM_GEM_DIRS = Gem.loaded_specs.values
                        .select { |spec| spec.name.start_with?('decidim') }
                        .to_h { |spec| [spec.name, spec.gem_dir] }

  def self.app_files(pattern)
    Rails.root.glob(pattern).map { |path| path.relative_path_from(Rails.root).to_s }
  end

  REPLACED = app_files('app/{views,cells,packs}/**/*.*').select do |path|
    DECIDIM_GEM_DIRS.values.any? { |dir| File.file?(File.join(dir, path)) }
  end - EXTENSION_POINTS
  RUBY_OVERRIDES = app_files('app/overrides/**/*_override.rb')
  # Our modules prepended/included into Decidim (config/initializers/decidim_zuerich_customization.rb) => their bases
  MIXINS = (INCLUDES + PREPENDS).group_by(&:last).to_h do |mixin, pairs|
    [Pathname(Module.const_source_location(mixin.name).first).relative_path_from(Rails.root).to_s, pairs.map(&:first)]
  end

  RSpec.describe 'Decidim overrides' do
    include DecidimOverrideChecks

    (DECIDIM_OVERRIDE_CHECKS.keys | REPLACED | RUBY_OVERRIDES | MIXINS.keys).sort.each do |file|
      it file do
        checks = DECIDIM_OVERRIDE_CHECKS.fetch(file) { fail_with "#{file} has no entry in DECIDIM_OVERRIDE_CHECKS" }
        expect_valid_entry(file, checks)
        targets = checks[:targets]
        missing = uncovered(file, targets)
        expect(missing).to be_empty, "Touches Decidim code its DECIDIM_OVERRIDE_CHECKS entry doesn't list " \
                                     "#{missing.inspect}:#{context(file, checks)}"

        actual = targets.to_h { |kind, md5s| [kind, md5s.to_h { |name, _| [name, md5_of(kind, name)] }] }
        gone = actual.values.flat_map { |md5s| md5s.select { |_, md5| md5.nil? }.keys }
        expect(gone).to be_empty, "No longer in Decidim, re-check #{gone.inspect}:#{context(file, checks)}"
        expect(actual).to eq(targets), "Decidim code changed, re-test and update the MD5s:#{context(file, checks)}  " \
                                       "Current: #{actual.inspect}\n"
      end
    end
  end

  private

  def fail_with(message)
    RSpec::Expectations.fail_with(message)
  end

  def expect_valid_entry(file, checks)
    message = "#{file} needs a description and targets in DECIDIM_OVERRIDE_CHECKS"
    expect(checks.values_at(:description, :targets)).to all(be_present), message
    unknown = (checks.keys - ENTRY_KEYS) + (checks[:targets].keys - TARGET_KINDS)
    expect(unknown).to be_empty, "#{file}: unknown keys #{unknown.inspect} in its DECIDIM_OVERRIDE_CHECKS entry"
  end

  def context(file, checks)
    "\n  File:    #{file}\n  What:    #{checks[:description]}\n  Tickets: #{checks.fetch(:tickets, ['-']).join(', ')}\n"
  end

  # Decidim code our file touches that its targets don't cover
  def uncovered(file, targets)
    return [file] - targets.fetch(:files, {}).keys.map { |key| without_gem(key) } if REPLACED.include?(file)
    return uncovered_by_override(file, targets) if RUBY_OVERRIDES.include?(file)
    return uncovered_by_mixin(mixin_overrides(MIXINS[file], defined_methods(file)), targets) if MIXINS.key?(file)

    []
  end

  # A reopened Decidim class prepending a module it defines is checked like a mixin over that class
  def uncovered_by_override(file, targets)
    prepended = prepend_overrides(file)
    prepended ? uncovered_by_mixin(prepended, targets) : uncovered_by_class_eval(file, targets)
  end

  # Each method the override defines, unless the targets cover its whole class or the class's file
  def uncovered_by_class_eval(file, targets)
    constant, methods = parse_override(file)
    class_file = Module.const_source_location(constant)&.first
    return [] if targets.fetch(:classes, {}).key?(constant)
    return [] if targets.fetch(:files, {}).keys.any? { |key| decidim_file(key) == class_file }

    methods.map { |method| "#{constant}##{method}" } - targets.fetch(:methods, {}).keys
  end

  # Each Decidim method the mixin overrides, unless the targets cover it, its base class or the file defining it
  def uncovered_by_mixin(overrides, targets)
    covered = targets.values.flat_map(&:keys) + targets.fetch(:files, {}).keys.map { |key| decidim_file(key) }
    overrides.reject { |override| override.intersect?(covered) }.map(&:first)
  end

  # Instance methods a mixin file defines; `def self.x` defines x on the mixin itself, not on the base
  def defined_methods(file)
    parse(file).grep(Prism::DefNode).reject(&:receiver).map(&:name)
  end

  # ['Base#method', Decidim file defining it, 'Base'] for each Decidim method the mixin overrides
  def mixin_overrides(bases, methods)
    bases.product(methods).filter_map do |base, method|
      path = upstream_file(base, method)
      ["#{base.name}##{method}", path, base.name] if path
    end
  end

  # Decidim file defining the method our mixin overrides: the next Decidim definition up the
  # ancestors (prepend), or the base's own file when `included do` replaced the method there
  def upstream_file(base, method)
    upstream = base.instance_method(method)
    upstream = upstream.super_method until upstream.nil? || decidim_path?(upstream.source_location.first)
    upstream&.source_location&.first ||
      (Module.const_source_location(base.name).first if method_node(base.name, method.to_s))
  end

  def decidim_path?(path)
    DECIDIM_GEM_DIRS.values.any? { |dir| path.start_with?("#{dir}/") }
  end

  def parse(file)
    all_nodes(tree(file))
  end

  def tree(file)
    Prism.parse_file(Rails.root.join(file).to_s).value
  end

  # The patched constant and the methods an override defines
  def parse_override(file)
    nodes = parse(file)
    class_eval = nodes.find { |node| node.is_a?(Prism::CallNode) && node.name == :class_eval }
    unless class_eval
      fail_with "#{file}: found neither `class_eval` nor a prepended module, the override check can't parse it"
    end

    [class_eval.receiver.full_name, nodes.grep(Prism::DefNode).map { |node| node.name.to_s }]
  end

  # mixin_overrides of each module an override prepends to the class it reopens, nil if it prepends none
  def prepend_overrides(file)
    pairs = prepends(file)
    return if pairs.empty?

    pairs.flat_map do |base, mixin|
      mixin_overrides([base], mixin.instance_methods(false) + mixin.private_instance_methods(false))
    end
  end

  # [reopened class, prepended module] for each `prepend` in an override
  def prepends(file)
    scoped_nodes(tree(file)).flat_map do |node, scope|
      next [] unless node.is_a?(Prism::CallNode) && node.name == :prepend && node.receiver.nil?

      node.arguments.arguments.map { |arg| [scope.constantize, "#{scope}::#{arg.full_name}".constantize] }
    end
  end

  # Each node with the name of the class/module it is nested in
  def scoped_nodes(node, scope = [])
    scope = [*scope, node.constant_path.full_name] if [Prism::ClassNode, Prism::ModuleNode].include?(node.class)
    [[node, scope.join('::')], *node.compact_child_nodes.flat_map { |child| scoped_nodes(child, scope) }]
  end

  def md5_of(kind, name)
    case kind
    when :files then (path = decidim_file(name)) && Digest::MD5.file(path).hexdigest
    when :classes then md5(class_node(name)&.slice)
    when :methods then md5(method_node(*name.split('#'))&.slice)
    end
  end

  def gem_name(key)
    first = key.split('/').first
    first if DECIDIM_GEM_DIRS.key?(first)
  end

  def without_gem(key)
    key.delete_prefix("#{gem_name(key)}/")
  end

  # Absolute path of a Decidim file, given as 'path' or 'gem/path'
  def decidim_file(key)
    dirs = gem_name(key) ? [DECIDIM_GEM_DIRS[gem_name(key)]] : DECIDIM_GEM_DIRS.values
    found = dirs.map { |dir| File.join(dir, without_gem(key)) }.select { |path| File.file?(path) }
    fail_with "#{key} exists in several Decidim gems, prefix it with the gem name" if found.size > 1
    found.first
  end

  def class_node(constant)
    file = Module.const_source_location(constant)&.first
    return unless file

    all_nodes(Prism.parse_file(file).value).find do |node|
      [Prism::ClassNode, Prism::ModuleNode].include?(node.class) &&
        node.constant_path.full_name.split('::').last == constant.demodulize
    end
  rescue NameError
    nil
  end

  def method_node(constant, method)
    all_nodes(class_node(constant)).grep(Prism::DefNode).find { |node| node.name.to_s == method }
  end

  def md5(source)
    source && Digest::MD5.hexdigest(source)
  end

  def all_nodes(node)
    return [] unless node

    [node, *node.compact_child_nodes.flat_map { |child| all_nodes(child) }]
  end
end
