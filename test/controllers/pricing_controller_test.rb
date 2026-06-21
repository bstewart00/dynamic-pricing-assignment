require "test_helper"
require "ostruct"

class Api::V1::PricingControllerTest < ActionDispatch::IntegrationTest
  setup do
    post api_v1_clear_cache_url # necessary to clear the class-static buffer
  end

  # Code review: Good. I definitely prefer the `test do` style over `def test_`, the string is much more readable.
  # Generally I prefer naming like `method_name - scenario - expected behavior`. 
  # You can collapse all tests in your editor and more easily identify the tests for each function/api, as one example.
  # The existing style, in my opinion, requires you to read the test names more carefully, can't scan it quickly.
  # Of course in practice i'm OK with writing within an existing style. I'm just demonstrating my preferences here.
  test "get - valid parameters - should return 200 success" do
    Async do
      mock_body = {
        'rates' => [
          
        ]
      }.to_json

      mock_response = RateApiClient::RateResponse.success([
        { 'period' => 'Summer', 'hotel' => 'FloatingPointResort', 'room' => 'SingletonRoom', 'rate' => '15000' }
      ])

      # Code review: Good. I agree that the tests don't need to be asserting on the actual HTTP requests with webmock.
      # We (should be able to) trust that the HTTP library (HTTParty) works, or separately unit test it to verify that it does.
      # The rest of the system can then be tested by mocking a simpler API client interface.
    RateApiClient.stub(:get_rate, mock_response) do
        get api_v1_pricing_url, params: {
          period: "Summer",
          hotel: "FloatingPointResort",
          room: "SingletonRoom"
        }

        assert_response :success
        assert_equal "application/json", @response.media_type

        json_response = JSON.parse(@response.body)
        assert_equal 15000, json_response["rate"]
      end
    end
  end

  test "get - valid parameters (different casing) - should return 200 success" do
    Async do
      mock_body = {
        'rates' => [
          
        ]
      }.to_json

      mock_response = RateApiClient::RateResponse.success([
        { 'period' => 'Summer'.downcase, 'hotel' => 'FloatingPointResort'.downcase, 'room' => 'SingletonRoom'.downcase, 'rate' => '15000' }
      ])

    RateApiClient.stub(:get_rate, mock_response) do
        get api_v1_pricing_url, params: {
          period: "Summer",
          hotel: "FloatingPointResort",
          room: "SingletonRoom"
        }

        assert_response :success
        assert_equal "application/json", @response.media_type

        json_response = JSON.parse(@response.body)
        assert_equal 15000, json_response["rate"]
      end
    end
  end

  test "get - rate API fails (rate not found) - should return 404 error" do
    Async do
      mock_response = RateApiClient::RateResponse.error(RateApiClient::RateApiErrorTypes::NoRatesFound, 'Rate not found')

      RateApiClient.stub(:get_rate, mock_response) do
        get api_v1_pricing_url, params: {
          period: "Summer",
          hotel: "FloatingPointResort",
          room: "SingletonRoom"
        }

        assert_response :not_found
        assert_equal "application/json", @response.media_type

        json_response = JSON.parse(@response.body)
        assert_includes json_response["error"], "Rate not found"
      end
    end
  end

  test "get - rate API fails (rate limit exceeded) - should return 429 error" do
    Async do
      mock_response = RateApiClient::RateResponse.error(RateApiClient::RateApiErrorTypes::RateLimitExceeded, 'Rate limit exceeded')

      RateApiClient.stub(:get_rate, mock_response) do
        get api_v1_pricing_url, params: {
          period: "Summer",
          hotel: "FloatingPointResort",
          room: "SingletonRoom"
        }

        assert_response :too_many_requests
        assert_equal "application/json", @response.media_type

        json_response = JSON.parse(@response.body)
        assert_includes json_response["error"], "Rate limit exceeded"
      end
    end
  end

  # TODO: could enumerate the other error cases

  test "get - missing parameters - should return 400 error" do
    Async do
      get api_v1_pricing_url

      assert_response :bad_request
      assert_equal "application/json", @response.media_type

      json_response = JSON.parse(@response.body)
      assert_includes json_response["error"], "Missing required parameters"
    end
  end

  test "get - empty parameters - should return 400 error" do
    Async do
      get api_v1_pricing_url, params: {
        period: "",
        hotel: "",
        room: ""
      }

      assert_response :bad_request
      assert_equal "application/json", @response.media_type

      json_response = JSON.parse(@response.body)
      assert_includes json_response["error"], "Missing required parameters"
    end
  end

  test "get - invalid period - should return 400 error" do
    Async do
      get api_v1_pricing_url, params: {
        period: "summer-2024",
        hotel: "FloatingPointResort",
        room: "SingletonRoom"
      }

      assert_response :bad_request
      assert_equal "application/json", @response.media_type

      json_response = JSON.parse(@response.body)
      assert_includes json_response["error"], "Invalid period"
    end
  end

  test "get - invalid hotel - should return 400 error" do
    Async do
      get api_v1_pricing_url, params: {
        period: "Summer",
        hotel: "InvalidHotel",
        room: "SingletonRoom"
      }

      assert_response :bad_request
      assert_equal "application/json", @response.media_type

      json_response = JSON.parse(@response.body)
      assert_includes json_response["error"], "Invalid hotel"
    end
  end

  test "get - invalid room - should return 400 error" do
    Async do
      get api_v1_pricing_url, params: {
        period: "Summer",
        hotel: "FloatingPointResort",
        room: "InvalidRoom"
      }

      assert_response :bad_request
      assert_equal "application/json", @response.media_type

      json_response = JSON.parse(@response.body)
      assert_includes json_response["error"], "Invalid room"
    end
  end
end
