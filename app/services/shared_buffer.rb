require 'async'

class SharedBuffer
  @@buffer = []
  @@buffered_keys = Set.new
  @@buffer_mutex = Mutex.new # This is a shared buffer across multiple requests in-progress, writes need to be thread-safe
  @@buffer_wait_promise = nil

  # @param max_wait_time_secs [Integer]
  # @param max_items_size [Integer]
  def initialize(max_wait_time_secs:, max_items_size:, &flush_block)
    @max_wait_time_secs = max_wait_time_secs
    @max_items_size = max_items_size
    @flush_block = flush_block
  end

  # @param parameters [Any]
  # @param cache_key [String]
  # @return Async::Promise
  def add(parameters, cache_key)
      items_to_flush = nil
      result_promise = Async::Promise.new

      @@buffer_mutex.synchronize do
        if @@buffered_keys.empty?
          Rails.logger.debug "SharedBuffer: Adding first item, start flush timer for #{@max_wait_time_secs} seconds"
          @@buffer_wait_promise = flush_after_max_timeout
        end
        
        if @@buffered_keys.include?(cache_key)
          Rails.logger.debug "SharedBuffer: Already buffered key: #{cache_key}, returning existing promise"
          result_promise = @@buffer.find { |item| item[:cache_key] == cache_key }[:result_promise]
        else
          @@buffer << { parameters: parameters, cache_key: cache_key, result_promise: result_promise }
          Rails.logger.debug "SharedBuffer: Adding to buffer: #{cache_key}, new size: #{@@buffer.size}"
          @@buffered_keys.add(cache_key)
        end

        is_buffer_full = @@buffer.size >= @max_items_size
        if is_buffer_full
          if @@buffer_wait_promise
            @@buffer_wait_promise.stop
            @@buffer_wait_promise = nil
          end
          items_to_flush = clear_buffer
        end
      end

      # Important for the block to not be called inside the mutex since it is expensive
      if items_to_flush
        Rails.logger.debug "SharedBuffer: Buffer is full, flushing #{items_to_flush.size} items"
        @flush_block.call(items_to_flush)
      end

      result_promise
  end

  private

  def flush_after_max_timeout
    Async do
      Rails.logger.debug "SharedBuffer: Started buffer wait task with max_wait_time_secs=#{@max_wait_time_secs}"
      sleep(@max_wait_time_secs)
      # Not sure why, but `sleep(5) is sometimes firing after ~4.2 seconds`,
      # so it's safer to forcefully flush than be strict on the timing comparing timestamps

      items_to_flush = nil
      Rails.logger.debug "SharedBuffer: Wait task finished sleeping, acquiring lock"

      @@buffer_mutex.synchronize do
        Rails.logger.debug "SharedBuffer: Wait task inside mutex"
        unless @@buffer.empty?
          items_to_flush = clear_buffer
        end
        @@buffer_wait_promise = nil
      end

      Rails.logger.debug "SharedBuffer: Buffer wait task finished, flushing #{items_to_flush&.size} items"

      if items_to_flush
        @flush_block.call(items_to_flush)
      end
    end
  end

  def clear_buffer
    items_to_flush = @@buffer.dup
    @@buffer.clear
    @@buffered_keys.clear

    items_to_flush
  end
end
