# frozen_string_literal: true

### Decidim Zuerich Override
#
# Created at: 2026-12-10
# Author: Thomas Burkhalter
# Ticket: https://github.com/puzzle/decidim-zuerich/issues/634
#
# Original:
#   Module: decidim-participatory_processes
#   Class: app/forms/decidim/participatory_processes/admin/participatory_process_form.rb
#
# Why?:
#   #634: Per-process setting so following the process counts as newsletter opt-in
#   for newsletters sent to its followers.
#
###

Decidim::ParticipatoryProcesses::Admin::ParticipatoryProcessForm.class_eval do
  attribute :follow_counts_as_newsletter_opt_in, :boolean, default: false
end
