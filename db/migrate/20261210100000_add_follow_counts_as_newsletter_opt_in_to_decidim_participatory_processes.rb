# frozen_string_literal: true

class AddFollowCountsAsNewsletterOptInToDecidimParticipatoryProcesses < ActiveRecord::Migration[7.2]
  def change
    add_column :decidim_participatory_processes, :follow_counts_as_newsletter_opt_in, :boolean, default: false, null: false
  end
end
