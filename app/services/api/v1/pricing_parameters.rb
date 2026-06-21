module Api::V1
  class PricingParameters
    attr_reader :period, :hotel, :room

    def initialize(period:, hotel:, room:)
      @period = period
      @hotel = hotel
      @room = room
    end

    # This class mainly exists to centralize the cache key generation
    def hash_key
      "pricing:#{@period.downcase}:#{@hotel.downcase}:#{@room.downcase}"
    end

    def to_h
      {
        'period' => @period,
        'hotel' => @hotel,
        'room' => @room
      }
    end
  end
end
