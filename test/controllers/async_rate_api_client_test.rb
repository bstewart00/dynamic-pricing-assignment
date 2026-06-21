require "test_helper"
require "ostruct"

class Api::V1::AsyncRateApiClientTest < ActiveSupport::TestCase
  setup do
    @cache = MemoryCache.new
    @sut = Api::V1::AsyncRateApiClient.new(@cache, timeout_secs: 1, buffer_max_wait_time_secs: 0.5, buffer_max_items_size: 3)
  end

  test 'get - cache hit - returns cached value immediately' do
    parameters = Api::V1::PricingParameters.new(period: 'Winter', hotel: 'HotelA', room: 'Room1')
    @cache.set(parameters.hash_key, '123')

    result_promise = @sut.get(parameters)

    assert_equal true, result_promise.completed?
    assert_equal 123, result_promise.value
  end

  test 'get - cache miss, successful API fetch - does one fetch for all values within buffer window and adds to cache' do
    Async do
      parameters1 = Api::V1::PricingParameters.new(period: 'Winter', hotel: 'HotelA', room: 'Room1')
      parameters2 = Api::V1::PricingParameters.new(period: 'Winter', hotel: 'HotelB', room: 'Room1')
      parameters3 = Api::V1::PricingParameters.new(period: 'Winter', hotel: 'HotelC', room: 'Room1')

      response = RateApiClient::RateResponse.success([
        parameters1.to_h.merge({ 'rate' => 1 }),
        parameters2.to_h.merge({ 'rate' => '2' }),
        parameters3.to_h.merge({ 'rate' => 3 })
      ])

      RateApiClient.stub(:get_rate, response) do
        result_promise1 = @sut.get(parameters1)
        assert_equal false, result_promise1.resolved?

        result_promise2 = @sut.get(parameters2)
        assert_equal false, result_promise2.resolved?

        result_promise3 = @sut.get(parameters3)

        assert_equal true, result_promise1.completed?
        assert_equal 1, result_promise1.value
        assert_equal true, result_promise2.completed?
        assert_equal 2, result_promise2.value
        assert_equal true, result_promise3.completed?
        assert_equal 3, result_promise3.value

        cached_value1 = @cache.get(parameters1.hash_key)
        assert_equal '1', cached_value1
        cached_value2 = @cache.get(parameters2.hash_key)
        assert_equal '2', cached_value2
        cached_value3 = @cache.get(parameters3.hash_key)
        assert_equal '3', cached_value3
      end
    end
  end

  test 'get - cache miss, failed API fetch - returns rejected promises' do
    Async do
      parameters1 = Api::V1::PricingParameters.new(period: 'Winter', hotel: 'HotelA', room: 'Room1')
      parameters2 = Api::V1::PricingParameters.new(period: 'Winter', hotel: 'HotelB', room: 'Room1')
      parameters3 = Api::V1::PricingParameters.new(period: 'Winter', hotel: 'HotelC', room: 'Room1')

      response = RateApiClient::RateResponse.error(RateApiClient::RateApiErrorTypes::ApiInternalError, 'Internal server error')

      RateApiClient.stub(:get_rate, response) do
        result_promise1 = @sut.get(parameters1)
        assert_equal false, result_promise1.resolved?

        result_promise2 = @sut.get(parameters2)
        assert_equal false, result_promise2.resolved?

        result_promise3 = @sut.get(parameters3)

        assert_equal true, result_promise1.failed?
        assert_equal 'api_internal_error: Internal server error', result_promise1.value.message
        assert_equal true, result_promise2.failed?
        assert_equal 'api_internal_error: Internal server error', result_promise2.value.message
        assert_equal true, result_promise3.failed?
        assert_equal 'api_internal_error: Internal server error', result_promise3.value.message

        cached_value1 = @cache.get(parameters1.hash_key)
        assert_nil cached_value1
        cached_value2 = @cache.get(parameters2.hash_key)
        assert_nil cached_value2
        cached_value3 = @cache.get(parameters3.hash_key)
        assert_nil cached_value3
      end
    end
  end
end
