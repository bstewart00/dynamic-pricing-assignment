# TODO: This could be extended to a Redis implementation fairly easily, as well as a multi-layer local -> redis cache.
class MemoryCache
  # @param ttl_secs [Integer] time to live for cache entries in seconds, 0 means no expiration
  def initialize(ttl_secs: 0)
    @ttl_secs = ttl_secs
    self.clear
  end
  
  # @param cache_key [String]
  def get(cache_key)
    cached_item = @cache[cache_key]
    if cached_item
      if cached_item[:expires_at].nil? || cached_item[:expires_at] > Time.now
        Rails.logger.debug "Cache hit for key: #{cache_key}"
        return cached_item[:value]
      else
        Rails.logger.debug "Cache expired for key: #{cache_key}"
        @cache.delete(cache_key)
      end
    else
      Rails.logger.debug "Cache miss for key: #{cache_key}"
    end

    nil
  end

  # @param cache_key [String]
  # @param value [String]
  def set(cache_key, value)
    Rails.logger.debug "Setting cache for key: #{cache_key}"
    @cache[cache_key] = { value: value, expires_at: @ttl_secs > 0 ? Time.now + @ttl_secs : nil }
  end

  def clear
    @cache = {}
  end
end