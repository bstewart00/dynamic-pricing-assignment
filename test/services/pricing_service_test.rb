require "test_helper"
require "ostruct"

class Api::V1::PricingServiceTest < ActiveSupport::TestCase
  setup do
    @mock_async_api_client = Minitest::Mock.new
  end

  test 'run - successful API response - returns rate' do
    parameters = Api::V1::PricingParameters.new(period: 'Summer', hotel: 'FloatingPointResort', room: 'SingletonRoom')
    sut = Api::V1::PricingService.new(@mock_async_api_client, parameters)

    mock_response = RateApiClient::RateResponse.success([
      parameters.to_h.merge({ 'rate' => 15000 })
    ])

    @mock_async_api_client.expect(:get, Async::Promise.new.tap { |p| p.resolve(15000) }, [parameters])

    sut.run(timeout_secs: 1)

    assert_equal true, sut.valid?
    assert_equal 15000, sut.result
  end

  test 'run - API error response - returns error' do
    parameters = Api::V1::PricingParameters.new(period: 'Summer', hotel: 'FloatingPointResort', room: 'SingletonRoom')
    sut = Api::V1::PricingService.new(@mock_async_api_client, parameters)

    mock_response = RateApiClient::RateResponse.error(RateApiClient::RateApiErrorTypes::ApiInternalError, 'Internal server error')

    @mock_async_api_client.expect(:get, Async::Promise.new.tap { |p| p.reject(RateApiClient::RateApiError.new('Internal server error', RateApiClient::RateApiErrorTypes::ApiInternalError)) }, [parameters])

    sut.run(timeout_secs: 1)

    assert_equal false, sut.valid?
    assert_equal 1, sut.errors.size
    assert_equal 500, sut.errors.first.status_code

    # as a unit test I probably wouldn't bother enumerating the error cases here.
  end
end
