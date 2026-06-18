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
    # @param price_cache [PriceCache]
    # @param parameters [PricingParameters]
    def initialize(price_cache:, parameters:)
      @price_cache = price_cache
      @parameters = parameters
    end

    def run
      cached_price, cache_key = @price_cache.get(@parameters)
      if cached_price
        @result = cached_price
        return
      end

      # Cache-miss
      # task = "async buffered api client".fetch(parameters)
      #    We don't care what happens inside here, it may be added to a buffer internally or trigger a fetch,
      #    as long as it eventually resolves to a price or an error.
      # task.wait(timeout: external_request_timeout)
      # price = task.result

      # TODO: Start to implement here
      # 1. Create cache key, check cache
      # 2. Cache-hit, return it immediately
      # 3. Cache-miss, add to internal buffer and wait 10 seconds
      # 4. Internal buffer guarantees that we have a _promise/future_ after 10 seconds
      # 5. Wait for the promise to resolve, up to a max timeout of 30 seconds on the request
      # 6. Add successful result to cache (this should be done internally within the promise, independent of the request timeout, so that the next request is a cache-hit)
      # 7. Return result or error
      response = RateApiClient.get_rate(period: @parameters.period, hotel: @parameters.hotel, room: @parameters.room)
      if response.success?
        @result = response.rates.find do |r| 
          r['period'].downcase == @parameters.period.downcase 
          && r['hotel'].downcase == @parameters.hotel.downcase 
          && r['room'].downcase == @parameters.room.downcase
        end&.dig('rate').to_i # Rate can be a string or integer (haven't seen float)
      else
        errors << response.error_message
      end
    end
  end
end
