class RateApiClient
  include HTTParty
  base_uri ENV.fetch('RATE_API_URL', 'http://localhost:8080')
  headers "Content-Type" => "application/json"
  headers 'token' => ENV.fetch('RATE_API_TOKEN', '04aa6f42aa03f220c2ae9a276cd68c62')

  default_timeout 60

  # @param period [String]
  # @param hotel [String]
  # @param room [String]
  # @return RateResponse
  def self.get_rate(period:, hotel:, room:)
    params = {
      attributes: [
        {
          period: period,
          hotel: hotel,
          room: room
        }
      ]
    }.to_json

    begin
      Rails.logger.debug "Fetching rate from Rate API with params: #{params}"
      response = self.post("/pricing", body: params)
      Rails.logger.debug "Fetching rate from Rate API: #{response.code} #{response.body}"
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
