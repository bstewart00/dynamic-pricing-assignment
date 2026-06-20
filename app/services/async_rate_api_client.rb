require 'async'

class AsyncRateApiClient
  attr_accessor :timeout_secs

  # @param cache [MemoryCache]
  def initialize(cache)
    @cache = cache
    @buffer = SharedBuffer.new(
      max_wait_time_secs: 5, 
      max_items_size: 2
    ) do |flushed_items|
      Rails.logger.debug "AsyncRateApiClient: Buffer flushed with #{flushed_items.size} items"
      fetch_rates(flushed_items)
    end
  end
  
  class ApiError < StandardError; end

  # @param parameters [PricingParameters]
  # @return Async::Promise<Integer>
  def get(parameters)
    cache_key = parameters.hash_key
    Rails.logger.debug "AsyncRateApiClient.get called with parameters: #{cache_key}"

    cached_price = @cache.get(cache_key)
    if cached_price
      result_promise = Async::Promise.new
      result_promise.resolve(cached_price.to_i)
      result_promise
    else
      @buffer.add(parameters, cache_key)
    end
  end

  private

  # @param buffered_items [Hash<{ parameters: PricingParameters, cache_key: String, result_promise: Async::Promise, timestamp: Time }>]}]
  # @return void
  def fetch_rates(buffered_items)
    buffered_items_by_cache_key = buffered_items.index_by { |item| item[:cache_key] }
    parameters_list = buffered_items.map { |item| item[:parameters] }

    Rails.logger.debug "Fetch task started for #{parameters_list.size} items"
    response = RateApiClient.get_rate(parameters_list, timeout_secs: self.timeout_secs)
    if response.success?
      rates = response.rates

      rates.each do |rate_info|
        parameters_from_response = Api::V1::PricingParameters.new(period: rate_info['period'], hotel: rate_info['hotel'], room: rate_info['room'])
        cache_key = parameters_from_response.hash_key
        price = rate_info['rate']
        @cache.set(cache_key, price.to_s)
        buffered_items_by_cache_key[cache_key][:result_promise].resolve(price.to_i)
      end

      Rails.logger.debug "Fetch task finished"
    else
      Rails.logger.debug "Fetch task failed"
      api_error = ApiError.new(response.error_message)
      buffered_items.each do |item|
        item[:result_promise].reject(api_error)
      end
    end
  end
end
