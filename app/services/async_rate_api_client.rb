require 'async'

class AsyncRateApiClient
  # @param cache [GenericCache]
  def initialize(cache)
    @cache = cache
  end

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
        puts "__DEBUG: Fetch task finished for key: #{cache_key}"
        price = rand(100..500)
        @cache.set(cache_key, price.to_s)
        result_promise.resolve(price)
      end
    end
    
    result_promise
  end
end
