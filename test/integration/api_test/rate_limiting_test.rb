# frozen_string_literal: true

require_relative '../../test_helper'

class Redmine::ApiTest::RateLimitingTest < Redmine::ApiTest::Base
  def setup
    super
    Redmine::ApiRateLimiter.reset!
    Redmine::ApiRateLimiter.enabled = true
    Redmine::ApiRateLimiter.limit = 2
    Redmine::ApiRateLimiter.window = 60
    @user = User.generate!
    @token = Token.create!(:user => @user, :action => 'api')
  end

  def teardown
    super
    Redmine::ApiRateLimiter.reset!
    User.current = nil
  end

  def api_get
    get '/users/current.json', :headers => {'X-Redmine-API-Key' => @token.value}
  end

  def test_api_caller_under_the_limit_is_allowed
    travel_to Time.utc(2026, 1, 1, 12, 0, 0) do
      2.times { api_get }
      assert_response :ok
    end
  end

  def test_api_caller_over_the_limit_gets_429
    travel_to Time.utc(2026, 1, 1, 12, 0, 0) do
      3.times { api_get }
      assert_response :too_many_requests
      assert response.headers['Retry-After'].present?, 'a 429 must carry Retry-After'
    end
  end

  def test_disabled_limiter_never_returns_429
    Redmine::ApiRateLimiter.enabled = false

    travel_to Time.utc(2026, 1, 1, 12, 0, 0) do
      5.times { api_get }
      assert_response :ok
    end
  end
end
