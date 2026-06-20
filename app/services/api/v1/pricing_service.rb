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
    # @param cache [PriceCache]
    # @param async_rate_api_client [AsyncRateApiClient]
    # @param parameters [PricingParameters]
    def initialize(cache, async_rate_api_client, parameters)
      @cache = cache
      @parameters = parameters
      @async_rate_api_client = async_rate_api_client
    end

    # @param timeout_secs [Integer]
    def run(timeout_secs:)
      result_promise = @async_rate_api_client.get(@parameters)
      begin
        # With Falcon web server, this will suspend the current fiber, not block
        price = result_promise.wait(timeout: timeout_secs)
        @result = price
      rescue Async::TimeoutError
        errors << "Request timed out"
      rescue => e
        errors << "Error fetching price: #{e.message}"
      end
    end
  end
end
