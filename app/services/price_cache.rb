class PriceCache
  def initialize
    @cache = {}
  end
  
  def get(period, hotel, room)
    key = cache_key(period, hotel, room)
    [@cache[key], key]
  end

  def set(period, hotel, room, price)
    key = cache_key(period, hotel, room)
    @cache[key] = price

  private

  def cache_key(period, hotel, room)
    "pricing:#{period.downcase}:#{hotel.downcase}:#{room.downcase}"
  end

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