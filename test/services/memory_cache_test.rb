require "test_helper"

class MemoryCacheTest < ActiveSupport::TestCase
  setup do
    @sut = MemoryCache.new(ttl_secs: 1)
    Timecop.freeze('2024-01-01 00:00:00')
  end

  test 'round trip behavior with TTL' do
    assert_nil @sut.get('key1')
    
    @sut.set('key1', 'value1')
    assert_equal 'value1', @sut.get('key1')

    Timecop.travel(0.5)
    assert_equal 'value1', @sut.get('key1')

    Timecop.travel(0.5)
    assert_nil @sut.get('key1')
  end
end
