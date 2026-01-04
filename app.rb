require 'sinatra'
require 'dotenv/load'
require 'json'
require 'faraday'

require_relative 'lib/x402/middleware'
require_relative 'lib/x402/client'
require_relative 'lib/x402/schemes'

# Load environment variables
evm_address = ENV['EVM_ADDRESS']
svm_address = ENV['SVM_ADDRESS']
facilitator_url = ENV['FACILITATOR_URL']
financial_datasets_api_key = ENV['FINANCIAL_DATASETS_API_KEY']

unless evm_address && svm_address && facilitator_url
  puts "Missing required environment variables (EVM_ADDRESS, SVM_ADDRESS, FACILITATOR_URL)"
  exit 1
end

unless financial_datasets_api_key
  puts "Warning: FINANCIAL_DATASETS_API_KEY is not set. Upstream requests will likely fail."
end

# Initialize Facilitator Client
facilitator_client = X402::Client.new(url: facilitator_url)

# Configuration for x402 Middleware
payment_config = {
  "GET /crypto/snapshot" => {
    schemes: [
      X402::ExactEvmScheme.new.to_h.merge({
        price: "$0.001",
        network: "eip155:84532",
        payTo: evm_address
      }),
      X402::ExactSvmScheme.new.to_h.merge({
        price: "$0.001",
        network: "solana:EtWTRABZaYq6iMfeYKouRu166VU2xqa1",
        payTo: svm_address
      })
    ]
  },
  "GET /crypto/historical" => {
    schemes: [
      X402::ExactEvmScheme.new.to_h.merge({
        # Higher price for historical data
        price: "$0.01",
        network: "eip155:84532",
        payTo: evm_address
      }),
      X402::ExactSvmScheme.new.to_h.merge({
        price: "$0.01",
        network: "solana:EtWTRABZaYq6iMfeYKouRu166VU2xqa1",
        payTo: svm_address
      })
    ]
  }
}

use X402::Middleware, payment_config, facilitator_client

# Helper to proxy requests to Financial Datasets
def fetch_financial_data(path, params)
  api_key = ENV['FINANCIAL_DATASETS_API_KEY']
  url = "https://api.financialdatasets.ai#{path}"
  
  conn = Faraday.new(url: url)
  response = conn.get do |req|
    req.headers['X-API-KEY'] = api_key
    req.params = params
  end

  [response.status, { 'Content-Type' => 'application/json' }, response.body]
end

get '/crypto/snapshot' do
  # Forward ticker param
  params.slice!('ticker')
  status, headers, body = fetch_financial_data('/crypto/prices/snapshot', params)
  [status, headers, body]
end

get '/crypto/historical' do
  # Forward allowed params
  # ticker, interval, interval_multiplier, start_date, end_date, limit
  allowed_params = %w[ticker interval interval_multiplier start_date end_date limit]
  proxy_params = params.select { |k, _| allowed_params.include?(k) }
  
  status, headers, body = fetch_financial_data('/crypto/prices', proxy_params)
  [status, headers, body]
end
