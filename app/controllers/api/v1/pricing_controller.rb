class Api::V1::PricingController < ApplicationController
  # How long for the end-user can wait
  FRONTEND_API_TIMEOUT_SECS = 10.seconds 
  # How long we wait for the underlying model API. This is longer than the frontend API to optimize requests
  # to the expensive model API. Don't make clients wait 30 seconds but the next request will probably be cached.
  BACKEND_API_TIMEOUT_SECS = 30.seconds

  VALID_PERIODS = %w[Summer Autumn Winter Spring].map(&:downcase).freeze
  VALID_HOTELS = %w[FloatingPointResort GitawayHotel RecursionRetreat].map(&:downcase).freeze
  VALID_ROOMS = %w[SingletonRoom BooleanTwin RestfulKing].map(&:downcase).freeze

  # Code review: My opinion here - I generally dislike before_actions, especially when there's multiple of them, often conditional. 
  # As well as if they manipulate params in various ways. You can quickly lose sight of how many parameters an action actually has.
  # I acknowledge this is conventional rails style, however. It's fine for a case with a single action, but later it will probably grow.

  def index
    period = params[:period]
    hotel  = params[:hotel]
    room   = params[:room]
    pricing_parameters = Api::V1::PricingParameters.new(period:, hotel:, room:)

    validation_error_message = validate_params(pricing_parameters)
    return render json: { error: validation_error_message }, status: :bad_request if validation_error_message

    # Code review: the controller style is good. IMO controllers should only be responsible for validation and dealing with HTTP.
    # Database and other logic should be delegated to a service.

    async_rate_api_client = Api::V1::AsyncRateApiClient.new(cache, timeout_secs: BACKEND_API_TIMEOUT_SECS)
    service = Api::V1::PricingService.new(async_rate_api_client, pricing_parameters)
    service.run(timeout_secs: FRONTEND_API_TIMEOUT_SECS)
    if service.valid?
      render json: { rate: service.result }
    else
      # it's easier to make consistent with validation errors, i'm not sure when multiple errors would happen or be useful to show
      first_error = service.errors.first

      # Not sure, but I would like to expose more information about the error than just the message
      # Definitely setting a more specific status code is important (in particular rate limiting 429 if that was implemented)
      render json: {
        error: first_error.message,
        underlying_error: first_error.underlying_error&.to_s
      }, status: first_error.status_code
    end
  end

  def clear_cache
    cache.clear
    render json: { message: 'Cache cleared' }
  end

  private

  # @param pricing_parameters [Api::V1::PricingParameters]
  def validate_params(pricing_parameters)
    # Code review: I noticed validation is case-sensitive, could be prone to typos

    unless pricing_parameters.period.present? && pricing_parameters.hotel.present? && pricing_parameters.room.present?
      return "Missing required parameters: period, hotel, room"
    end

    unless VALID_PERIODS.include?(pricing_parameters.period.downcase)
      return "Invalid period. Must be one of: #{VALID_PERIODS.join(', ')}"
    end

    unless VALID_HOTELS.include?(pricing_parameters.hotel.downcase)
      return "Invalid hotel. Must be one of: #{VALID_HOTELS.join(', ')}"
    end

    unless VALID_ROOMS.include?(pricing_parameters.room.downcase)
      return "Invalid room. Must be one of: #{VALID_ROOMS.join(', ')}"
    end

    nil
  end

  def cache
    @@cache ||= MemoryCache.new # needs to persist between requests for now, until using Redis or something
  end
end
