class RateApiClient
  include HTTParty
  base_uri ENV.fetch('RATE_API_URL', 'http://localhost:8080')
  headers "Content-Type" => "application/json"
  headers 'token' => ENV.fetch('RATE_API_TOKEN', '04aa6f42aa03f220c2ae9a276cd68c62')

  default_timeout 60

  # @param parameters_list [Array<PricingParameters>]
  # @return RateResponse
  def self.get_rate(parameters_list, timeout_secs: nil)
    params = {
      attributes: parameters_list.map(&:to_h)
    }.to_json

    begin
      response = self.post("/pricing", body: params, timeout: timeout_secs)
      RateResponse.from_raw_response(response)
    rescue Timeout::Error
      RateResponse.error('Request timed out')
    rescue => e
      RateResponse.error("Could not connect to Price API: #{e.message}")
    end
  end

  class RateResponse
    # success: boolean
    # rates: Array<{ period, hotel, room, rate }>
    # error_message: string
    attr_reader :success, :rates, :error_message

    def self.success(rates)
      new(true, rates, nil)
    end

    def self.error(message)
      # TODO: Add status code
      new(false, nil, message)
    end

    def self.from_raw_response(response)
      if response.success?
        parsed_response = JSON.parse(response.body)
        if parsed_response['status'] == 'error'
          RateResponse.error(parsed_response['message'] || 'Unknown price API error')
        else
          rates = parsed_response['rates'] || []
          if rates.empty?
            # I did consider the general case where we asked for X rates, received < X rates. Didn't think it was worth implementing but could be done if needed.
            # Generally assuming that there's no mixed failure scenarios. All rates will be returned or none will.
            return RateResponse.error('No rates available')
          else
            RateResponse.success(rates)
          end
        end
      else
        # 500 or other error, may or may not contain a json error
        begin
          parsed_response = JSON.parse(response.body)
          RateResponse.error(parsed_response['error'] || 'Unknown price API error')
        rescue JSON::ParserError
          RateResponse.error('Unknown price API error')
        end
      end
    end

    def success?
      @success
    end

    private

    def initialize(success, rates, error_message)
      @success = success
      @rates = rates
      @error_message = error_message
    end
  end
end
