require 'async'

module Api::V1
  # Code review: My opinion on class design:
  # - Conceptually I would rather see PricingService.new(api_client).run(period:, hotel:, room:)
  # - The current code implies that the service is single-use. The rails result/errors pattern also encourages it.
  # - Of course in Rails services are being constructed in each request, but we should consider what parameters are actually "dynamic" vs "static"
  # - API client is a dependency that should be injected. This dependency could in theory have initialization cost. 
  # - In theory, if we wanted to fetch multiple rooms/hotels/periods within a single request, it's useful to re-use the service instance and call it multiple times.
  #    - Even if we aren't doing this right now, I argue it's still useful to design the API this way as a mental model.
  # - However, HTTParty wants to use a static interface so it can't be injected anyway
  class PricingService < BaseService
    # @param async_rate_api_client [AsyncRateApiClient]
    # @param parameters [PricingParameters]
    def initialize(async_rate_api_client, parameters)
      @parameters = parameters
      @async_rate_api_client = async_rate_api_client
    end

    # @param timeout_secs [Integer]
    # result set to price Integer if successful
    def run(timeout_secs:)
      # TODO: There is an opportunity for tracking metrics on the parameters here

      result_promise = @async_rate_api_client.get(@parameters)
      begin
        # With Falcon web server, this will suspend the current fiber, not block
        price = result_promise.wait(timeout: timeout_secs)
        @result = price
      rescue RateApiClient::RateApiError => e
        errors << PricingServiceError.from_rate_api_error(e)
      rescue Async::TimeoutError => e
        errors << PricingServiceError.new("Request timed out", 500, e)
      rescue => e
        errors << PricingServiceError.new("Unknown error fetching price", 500, e)
      end
    end

    class PricingServiceError < StandardError
      attr_reader :status_code, :underlying_error

      def initialize(message, status_code, underlying_error = nil)
        super(message)
        @status_code = status_code
        @underlying_error = underlying_error
      end

      def self.from_rate_api_error(rate_api_error)
        case rate_api_error.error_type
        when RateApiClient::RateApiErrorTypes::ApiTimeout
          new(rate_api_error.message, 500, rate_api_error)
        when RateApiClient::RateApiErrorTypes::ApiConnectionError
          new(rate_api_error.message, 502, rate_api_error)
        when RateApiClient::RateApiErrorTypes::ApiInternalError
          new(rate_api_error.message, 500, rate_api_error)
        when RateApiClient::RateApiErrorTypes::MalformedResponse
          new(rate_api_error.message, 500, rate_api_error)
        when RateApiClient::RateApiErrorTypes::NoRatesFound
          new(rate_api_error.message, 404, rate_api_error)
        when RateApiClient::RateApiErrorTypes::RateLimitExceeded
          new(rate_api_error.message, 429, rate_api_error)
        else
          new(rate_api_error.message, 500, rate_api_error)
        end
      end
    end
  end
end
