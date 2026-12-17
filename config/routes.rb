# frozen_string_literal: true

Rails.application.routes.draw do
  # Decidim unsubscribes on GET; mail link scanners open links. GET only asks, this POST unsubscribes.
  post 'newsletters/unsubscribe', to: 'decidim/newsletters#unsubscribe'

  mount Decidim::Core::Engine => '/'
  # For details on the DSL available within this file, see http://guides.rubyonrails.org/routing.html

  get 'status/health', to: 'status#health'
  get 'status/readiness', to: 'status#readiness'
end
