require "test_helper"

class SharedBufferTest < ActiveSupport::TestCase
  test 'add - single item below max size - flushes after wait time' do
    Async do
      flushed_items = nil
      sut = SharedBuffer.new(max_wait_time_secs: 1, max_items_size: 3) do |items|
        flushed_items = items
      end

      promise1 = sut.add('item1', 'key1')

      assert_equal(nil, flushed_items)

      sleep(1)

      assert_equal 1, flushed_items.size
      assert_equal ['item1'], flushed_items.map { |item| item[:parameters] }
      assert_equal ['key1'], flushed_items.map { |item| item[:cache_key] }
      assert_equal [false], flushed_items.map { |item| item[:result_promise].completed? }
    end
  end

  test 'add - should flush buffer when max_items_size is reached' do
    Async do
      flushed_items = nil
      sut = SharedBuffer.new(max_wait_time_secs: 1, max_items_size: 3) do |items|
        flushed_items = items
      end

      promise1 = sut.add('item1', 'key1')
      promise2 = sut.add('item2', 'key2')
      promise3 = sut.add('item3', 'key3')

      assert_equal 3, flushed_items.size
      assert_equal ['item1', 'item2', 'item3'], flushed_items.map { |item| item[:parameters] }
      assert_equal ['key1', 'key2', 'key3'], flushed_items.map { |item| item[:cache_key] }
      assert_equal [false, false, false], flushed_items.map { |item| item[:result_promise].completed? }
    end
  end

  test 'add - multiple items with same cache key - are merged' do
    Async do
      flushed_items = nil
      sut = SharedBuffer.new(max_wait_time_secs: 1, max_items_size: 3) do |items|
        flushed_items = items
      end

      promise1 = sut.add('item1', 'key1')
      promise2 = sut.add('item1', 'key1')
      promise3 = sut.add('item1', 'key1')
      promise4 = sut.add('item2', 'key2')
      promise5 = sut.add('item3', 'key3')

      assert_equal 3, flushed_items.size
      assert_equal ['item1', 'item2', 'item3'], flushed_items.map { |item| item[:parameters] }
      assert_equal ['key1', 'key2', 'key3'], flushed_items.map { |item| item[:cache_key] }
      assert_equal [false, false, false], flushed_items.map { |item| item[:result_promise].completed? }
    end
  end
end
