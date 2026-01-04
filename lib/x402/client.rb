require 'faraday'
require 'json'

module X402
  class Client
    def initialize(url:)
      @url = url
      @connection = Faraday.new(url: url) do |f|
        f.request :json
        f.response :json
        f.adapter Faraday.default_adapter
      end
    end

    def verify(payment_token:)
      # Assuming POST /verify with { token: "..." } based on common patterns.
      # Will need to adjust if the Facilitator API differs.
      response = @connection.post('/verify') do |req|
        req.body = { token: payment_token }
      end

      response.success?
    rescue Faraday::Error => e
      puts "Error verifying payment: #{e.message}"
      false
    end
  end
end
