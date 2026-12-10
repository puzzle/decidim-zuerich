# frozen_string_literal: true

### Decidim Zuerich Override
#
# Created at: 2026-12-10
# Author: Thomas Burkhalter
# Ticket: https://github.com/puzzle/decidim-zuerich/issues/634
#
# Original:
#   Module: decidim-participatory_processes
#   Class: app/commands/decidim/participatory_processes/admin/update_participatory_process.rb
#
# Why?:
#   #634: Persist follow_counts_as_newsletter_opt_in on update.
#
###

Decidim::ParticipatoryProcesses::Admin::UpdateParticipatoryProcess.class_eval do
  fetch_form_attributes :follow_counts_as_newsletter_opt_in
end
