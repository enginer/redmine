# frozen_string_literal: true

require_relative '../../../test_helper'

class Redmine::ApiRateLimiterTest < ActiveSupport::TestCase
  def build_limiter(limit:, window: 60)
    Redmine::ApiRateLimiter.new(
      :limit => limit,
      :window => window,
      :store => ActiveSupport::Cache::MemoryStore.new
    )
  end

  def test_allows_requests_up_to_the_limit_then_blocks
    limiter = build_limiter(:limit => 3)

    3.times do |i|
      assert_not limiter.add_request('user:1').limited?, "request #{i + 1} should be allowed"
    end
    assert limiter.add_request('user:1').limited?, 'the 4th request should be limited'
  end

  def test_distinct_callers_have_independent_buckets
    limiter = build_limiter(:limit => 1)

    assert_not limiter.add_request('user:1').limited?
    assert_not limiter.add_request('user:2').limited?, 'a different caller has its own bucket'
    assert limiter.add_request('user:1').limited?, 'user:1 is now over its own limit'
  end

  def test_count_resets_after_the_window_elapses
    limiter = build_limiter(:limit => 1, :window => 60)

    travel_to Time.utc(2026, 1, 1, 0, 0, 30) do
      assert_not limiter.add_request('user:1').limited?
      assert limiter.add_request('user:1').limited?, 'second request in the same window is blocked'
    end

    travel_to Time.utc(2026, 1, 1, 0, 1, 30) do
      assert_not limiter.add_request('user:1').limited?, 'a new window starts the count fresh'
    end
  end

  def test_limit_falls_back_to_configuration
    Redmine::ApiRateLimiter.reset!
    Redmine::Configuration.stubs(:[]).with('api_rate_limit_per_minute').returns(120)

    assert_equal 120, Redmine::ApiRateLimiter.limit
  ensure
    Redmine::ApiRateLimiter.reset!
  end

  def test_enabled_reads_configuration
    Redmine::ApiRateLimiter.reset!
    Redmine::Configuration.stubs(:[]).with('api_rate_limit_enabled').returns(true)

    assert Redmine::ApiRateLimiter.enabled?, 'configuration should enable the limiter'
  ensure
    Redmine::ApiRateLimiter.reset!
  end
end
