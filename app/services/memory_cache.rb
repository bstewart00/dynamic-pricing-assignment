class MemoryCache
  def initialize
    self.clear
  end
  
  # @param cache_key [String]
  def get(cache_key)
    @cache[cache_key]
  end

  # @param cache_key [String]
  # @param value [String]
  def set(cache_key, value)
    @cache[cache_key] = value
  end

  def clear
    @cache = {}
  end
end