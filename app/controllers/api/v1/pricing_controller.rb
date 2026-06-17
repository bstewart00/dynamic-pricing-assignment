class Api::V1::PricingController < ApplicationController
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

    validation_error_message = validate_params(period, hotel, room)
    return render json: { error: validation_error_message }, status: :bad_request if validation_error_message

    # Code review: the controller style is good. IMO controllers should only be responsible for validation and dealing with HTTP.
    # Database and other logic should be delegated to a service.
    service = Api::V1::PricingService.new(period:, hotel:, room:)
    service.run
    if service.valid?
      render json: { rate: service.result }
    else
      render json: { error: service.errors.join(', ') }, status: :bad_request
    end
  end

  private

  # @param period [String]
  # @param hotel [String]
  # @param room [String]
  def validate_params(period, hotel, room)
    # Code review: I noticed validation is case-sensitive, could be prone to typos

    unless period.present? && hotel.present? && room.present?
      return "Missing required parameters: period, hotel, room"
    end

    unless VALID_PERIODS.include?(period.downcase)
      return "Invalid period. Must be one of: #{VALID_PERIODS.join(', ')}"
    end

    unless VALID_HOTELS.include?(hotel.downcase)
      return "Invalid hotel. Must be one of: #{VALID_HOTELS.join(', ')}"
    end

    unless VALID_ROOMS.include?(room.downcase)
      return "Invalid room. Must be one of: #{VALID_ROOMS.join(', ')}"
    end

    nil
  end
end
