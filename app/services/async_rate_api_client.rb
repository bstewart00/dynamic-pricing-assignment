require 'async'

class AsyncRateApiClient
  # @param cache [MemoryCache]
  def initialize(cache)
    @cache = cache
  end

  class ApiError < StandardError; end

  # @param parameters [PricingParameters]
  # @return Async::Promise<Integer>
  def get(parameters, timeout_secs: nil)
    result_promise = Async::Promise.new
    cache_key = parameters.hash_key
    Rails.logger.debug "AsyncRateApiClient.get called with parameters: #{cache_key}"

    cached_price = @cache.get(cache_key)
    if cached_price
      result_promise.resolve(cached_price.to_i)
      Rails.logger.debug "Cache hit for key: #{cache_key}, price: #{cached_price}"
    else
      # Buffering:
      # - If buffer empty, add to buffer (cache key + result promise) + current time
      # 2 conditions to flush the buffer:
      # - 10 seconds have passed since the first item was added
      # - Buffer window is full
      # On flush:
      # - Fetch all buffered items
      # - Resolve all promises

      Async do
        fetch_rates(parameters, cache_key, result_promise)
      end
    end
    
    result_promise
  end

  private

  # @param parameters [PricingParameters]
  # @param cache_key [String]
  # @param result_promise [Async::Promise]
  # @return void
  def fetch_rates(parameters, cache_key, result_promise)
    RateApiClient.get_rate(period: parameters.period, hotel: parameters.hotel, room: parameters.room)

    Rails.logger.debug "Fetch task started for key: #{cache_key}"
    response = RateApiClient.get_rate(period: parameters.period, hotel: parameters.hotel, room: parameters.room)
    if response.success?
      rates = response.rates
      price = rates.first['rate']
      @cache.set(cache_key, price.to_s)
      Rails.logger.debug "Fetch task finished for key: #{cache_key}"
      result_promise.resolve(price)
    else
      Rails.logger.debug "Fetch task failed for key: #{cache_key}: #{response.error_message}"
      result_promise.reject(ApiError.new(response.error_message))
    end
  end
end
