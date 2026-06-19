class PriceCache
  def initialize
    @cache = {}
  end
  
  # @param price_parameters [PricingParameters]
  def get(price_parameters)
    @cache[price_parameters.hash_key]
  end

  # @param price_parameters [PricingParameters]
  # @param price [Integer]
  def set(price_parameters, price)
    @cache[price_parameters.hash_key] = price
  end

  private

  class CacheResult
    attr_reader :price, :cache_key, :period, :hotel, :room

    def initialize(price, cache_key, period, hotel, room)
      @price = price
      @cache_key = cache_key
      @period = period
      @hotel = hotel
      @room = room
    end

    def api_parameters
      {
        period: @period,
        hotel: @hotel,
        room: @room
      }
    end
  end
end