class RateApiClient
  include HTTParty
  base_uri ENV.fetch('RATE_API_URL', 'http://localhost:8080')
  headers "Content-Type" => "application/json"
  headers 'token' => ENV.fetch('RATE_API_TOKEN', '04aa6f42aa03f220c2ae9a276cd68c62')

  default_timeout 60

  module RateApiErrorTypes
    ApiTimeout = "api_timeout"
    ApiConnectionError = "api_connection_error"
    ApiInternalError = "api_internal_error"
    MalformedResponse = "malformed_response"
    NoRatesFound = "no_rates_found"
    RateLimitExceeded = "rate_limit_exceeded"
  end

  class RateApiError < StandardError
    attr_reader :error_type

    # @param message [String]
    # @param error_type [RateApiErrorTypes]
    def initialize(message, error_type)
      super(message)
      @message = message
      @error_type = error_type
    end

    def to_s
      "#{error_type}: #{@message}"
    end
  end

  # @param parameters [PricingParameters]
  # @return RateResponse
  def self.get_rate(parameters, timeout_secs: nil)
    get_rates([parameters], timeout_secs: timeout_secs)
  end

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
      RateResponse.error(RateApiErrorTypes::ApiTimeout, 'Request timed out')
    rescue => e
      RateResponse.error(RateApiErrorTypes::ApiConnectionError, e.message)
    end
  end

  class RateResponse
    # success: boolean
    # rates: Array<{ period, hotel, room, rate }>
    # error: RateApiError
    attr_reader :success, :rates, :error

    def self.success(rates)
      new(success: true, rates: rates, error: nil)
    end

    def self.error(error_type, message)
      new(success: false, rates: nil, error: RateApiError.new(message, error_type))
    end

    def self.from_raw_response(response)
      if response.success?
        parsed_response = JSON.parse(response.body)
        if parsed_response['status'] == 'error'
          RateResponse.error(RateApiErrorTypes::ApiInternalError, parsed_response['message'] || 'Unknown price API internal error')
        else
          rates = parsed_response['rates'] || []
          if rates.empty?
            # I did consider the general case where we asked for X rates, received < X rates. Didn't think it was worth implementing but could be done if needed.
            # Generally assuming that there's no mixed failure scenarios. All rates will be returned or none will.
            return RateResponse.error(RateApiErrorTypes::NoRatesFound, 'No rates found')
          else
            RateResponse.success(rates)
          end
        end
      elsif response.code == 429
        # TODO: Haven't verified if the model API returns 429 when it exceeds rate limit. Would be useful to forward to the client.
        RateResponse.error(RateApiErrorTypes::RateLimitExceeded, 'Rate API rate limit exceeded')
      else
        # 500 or other error, may or may not contain a json error
        begin
          parsed_response = JSON.parse(response.body)
          RateResponse.error(RateApiErrorTypes::ApiInternalError, parsed_response['error'] || 'Unknown price API internalerror')
        rescue JSON::ParserError
          RateResponse.error(RateApiErrorTypes::MalformedResponse, 'Malformed price API response')
        end
      end
    end

    def success?
      @success
    end

    private

    def initialize(success:, rates:, error:)
      @success = success
      @rates = rates
      @error = error
    end
  end
end
