module Api::V1
  class PricingParameters
    attr_reader :period, :hotel, :room

    def initialize(period:, hotel:, room:)
      @period = period
      @hotel = hotel
      @room = room
    end

    def hash_key
      "pricing:#{@period.downcase}:#{@hotel.downcase}:#{@room.downcase}"
    end
  end
end
