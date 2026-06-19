require 'async'

class AsyncRateApiClient
  # @param cache [GenericCache]
  def initialize(cache)
    @cache = cache
  end

  class ApiError < StandardError; end

  # @param parameters [PricingParameters]
  # @return Async::Promise<Integer>
  def get(parameters, timeout_secs: nil)
    result_promise = Async::Promise.new
    cache_key = parameters.hash_key
    puts "__DEBUG: AsyncRateApiClient.get called with parameters: #{cache_key}"

    cached_price = @cache.get(cache_key)
    if cached_price
      result_promise.resolve(cached_price.to_i)
      puts "__DEBUG: Cache hit for key: #{cache_key}, price: #{cached_price}"
    else

      # Fake impl for now
      Async do
        puts "__DEBUG: Fetch task started for key: #{cache_key}"
        sleep 5
        response = RateApiClient::RateResponse.success([
            {
              "period": parameters.period,
              "hotel": parameters.hotel,
              "room": parameters.room,
              "rate": rand(100..500)
            }
        ])
        # response = RateApiClient.get_rate(period: parameters.period, hotel: parameters.hotel, room: parameters.room)
        if response.success?
          rates = response.rates
        else
          result_promise.reject(ApiError.new(response.error_message))
        end

        puts "__DEBUG: Fetch task finished for key: #{cache_key}"
        price = rates.first[:rate]
        @cache.set(cache_key, price.to_s)
        result_promise.resolve(price)
      end
    end
    
    result_promise
  end
end
