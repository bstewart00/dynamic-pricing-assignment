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
    FRONTEND_API_TIMEOUT_SECS = 10.seconds
    BACKEND_API_TIMEOUT_SECS = 30.seconds

    # @param price_cache [PriceCache]
    # @param async_rate_api_client [AsyncRateApiClient]
    # @param parameters [PricingParameters]
    def initialize(price_cache, async_rate_api_client, parameters)
      @price_cache = price_cache
      @parameters = parameters
      @async_rate_api_client = async_rate_api_client
    end

    def run
      # TODO: Start to implement here
      # 1. Create cache key, check cache
      # 2. Cache-hit, return it immediately
      # 3. Cache-miss, add to internal buffer and wait 10 seconds
      # 4. Internal buffer guarantees that we have a _promise/future_ after 10 seconds (the fetch being sent)
      # 5. Wait for the promise to resolve, up to a max timeout of 30 seconds on the request
      # 6. Add successful result to cache (this should be done independent of the frontend API promise, to try to prepare the cache for future requests)
      # 7. Return result or error
      result_promise = @async_rate_api_client.get(@parameters, timeout_secs: BACKEND_API_TIMEOUT_SECS)
      begin
        price = result_promise.wait(timeout: FRONTEND_API_TIMEOUT_SECS)
        @result = price
      rescue Async::TimeoutError
        errors << "Request timed out"
      rescue => e
        errors << "Error fetching price: #{e.message}"
      end
    end
  end
end
