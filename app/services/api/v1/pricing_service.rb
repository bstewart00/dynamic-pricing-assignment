module Api::V1
  # Code review: My opinion on class design:
  # - Conceptually I would rather see PricingService.new(api_client).run(period:, hotel:, room:)
  # - The current code implies that the service is single-use
  # - Of course in Rails services are being constructed in each request, but we should consider what parameters are actually "dynamic" vs "static"
  # - API client is a dependency that should be injected. This dependency could in theory have initialization cost. 
  # - In theory, if we wanted to fetch multiple rooms/hotels/periods within a single request, it's useful to re-use the service instance and call it multiple times.
  #    - Even if we aren't doing this right now, I argue it's still useful to design the API this way as a mental model.
  # - However, HTTParty wants to use a static interface so it's not really possible here anyway.
  class PricingService < BaseService
    def initialize(period:, hotel:, room:)
      @period = period
      @hotel = hotel
      @room = room
    end

    def run
      # TODO: Start to implement here
      # 1. Create cache key, check cache
      # 2. Cache-hit, return it immediately
      # 3. Cache-miss, add to internal buffer and wait 10 seconds
      # 4. Internal buffer guarantees that we have a _promise/future_ after 10 seconds
      # 5. Wait for the promise to resolve, up to a max timeout of 30 seconds on the request
      # 6. Add successful result to cache (this should be done internally within the promise, independent of the request timeout, so that the next request is a cache-hit)
      # 7. Return result or error
      rate = RateApiClient.get_rate(period: @period, hotel: @hotel, room: @room)
      if rate.success?
        parsed_rate = JSON.parse(rate.body)
        @result = parsed_rate['rates'].detect { |r| r['period'] == @period && r['hotel'] == @hotel && r['room'] == @room }&.dig('rate')
      else
        errors << rate.body['error']
      end
    end
  end
end
