# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Status endpoints' do
  describe 'GET /status/health' do
    it 'reports ok' do
      get '/status/health'

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq('status' => 'ok')
    end
  end

  describe 'GET /status/readiness' do
    it 'reports ok when the database answers' do
      get '/status/readiness'

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq('status' => 'ok', 'message' => 'OK')
    end
  end
end
