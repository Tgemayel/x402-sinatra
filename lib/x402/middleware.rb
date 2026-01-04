require 'json'

module X402
  class Middleware
    def initialize(app, config, facilitator_client)
      @app = app
      @config = config # Hash of path => payment_options
      @client = facilitator_client
    end

    def call(env)
      request = Rack::Request.new(env)
      path_config = @config.find { |route, _| match_route?(route, request) }

      # If the route is not protected, pass it through
      return @app.call(env) unless path_config

      payment_options = path_config[1]
      
      # Check for Authorization header or X-Payment-Token
      payment_token = get_payment_token(request)

      if payment_token
        if @client.verify(payment_token: payment_token)
          return @app.call(env)
        else
          return [402, { 'Content-Type' => 'application/json' }, [{ error: 'Invalid payment token' }.to_json]]
        end
      else
        # Return 402 with options
        headers = { 
          'Content-Type' => 'application/json',
          'WWW-Authenticate' => 'x402' 
        }
        body = { schemes: payment_options[:schemes] }.to_json
        return [402, headers, [body]]
      end
    end

    private

    def match_route?(route_def, request)
      # Simple matching: "GET /weather"
      method, path = route_def.split(' ')
      request.request_method == method && request.path_info == path
    end

    def get_payment_token(request)
      # Check Authorization: x402 <token>
      auth_header = request.env['HTTP_AUTHORIZATION']
      if auth_header&.start_with?('x402 ')
        return auth_header.split(' ').last
      end
      
      # Fallback to X-Payment-Token
      request.env['HTTP_X_PAYMENT_TOKEN']
    end
  end
end
