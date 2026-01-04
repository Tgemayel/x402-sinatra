require 'sinatra'
require 'dotenv/load'
require 'json'

require_relative 'lib/x402/middleware'
require_relative 'lib/x402/client'
require_relative 'lib/x402/schemes'

# Load environment variables
evm_address = ENV['EVM_ADDRESS']
svm_address = ENV['SVM_ADDRESS']
facilitator_url = ENV['FACILITATOR_URL']

unless evm_address && svm_address && facilitator_url
  puts "Missing required environment variables (EVM_ADDRESS, SVM_ADDRESS, FACILITATOR_URL)"
  exit 1
end

# Initialize Facilitator Client
facilitator_client = X402::Client.new(url: facilitator_url)

# Configuration for x402 Middleware
payment_config = {
  "GET /weather" => {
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
  }
}

use X402::Middleware, payment_config, facilitator_client

get '/weather' do
  content_type :json
  {
    report: {
      weather: "sunny",
      temperature: 70
    }
  }.to_json
end
