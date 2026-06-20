class MemoryCache
  def initialize
    self.clear
  end
  
  # @param cache_key [String]
  def get(cache_key)
    value = @cache[cache_key]
    if value
      Rails.logger.debug "Cache hit for key: #{cache_key}"
    else
      Rails.logger.debug "Cache miss for key: #{cache_key}"
    end

    value
  end

  # @param cache_key [String]
  # @param value [String]
  def set(cache_key, value)
    Rails.logger.debug "Setting cache for key: #{cache_key}"
    @cache[cache_key] = value
  end

  def clear
    @cache = {}
  end
end