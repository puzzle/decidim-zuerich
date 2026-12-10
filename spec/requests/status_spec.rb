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

    it 'reports an error when the database is unreachable' do
      allow(ActiveRecord::Base.connection).to receive(:execute).and_call_original
      allow(ActiveRecord::Base.connection).to receive(:execute).with('SELECT 1').and_raise(PG::ConnectionBad)

      get '/status/readiness'

      expect(response).to have_http_status(:internal_server_error)
      expect(response.parsed_body['status']).to eq('service_unavailable')
    end
  end
end
