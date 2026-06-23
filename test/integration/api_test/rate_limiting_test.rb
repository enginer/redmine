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

  def test_api_response_carries_rate_limit_headers
    travel_to Time.utc(2026, 1, 1, 12, 0, 0) do
      api_get
      assert_response :ok
      assert_equal '2', response.headers['X-RateLimit-Limit']
      assert_equal '1', response.headers['X-RateLimit-Remaining']
      assert response.headers['X-RateLimit-Reset'].present?, 'X-RateLimit-Reset must be set'
    end
  end

  def test_anonymous_callers_get_a_tighter_limit_than_authenticated
    Redmine::ApiRateLimiter.limit = 5
    Redmine::ApiRateLimiter.anonymous_limit = 1

    travel_to Time.utc(2026, 1, 1, 12, 0, 0) do
      # Authenticated Caller: three requests stay under the limit of 5.
      3.times { api_get }
      assert_response :ok

      # Anonymous Caller (no API key): the second request exceeds the limit of 1.
      get '/users/current.json'
      get '/users/current.json'
      assert_response :too_many_requests
    end
  end

  def test_429_body_carries_the_localized_message
    travel_to Time.utc(2026, 1, 1, 12, 0, 0) do
      3.times { api_get }
      assert_response :too_many_requests
      assert_includes response.body, I18n.t(:error_api_rate_limit_exceeded)
    end
  end

  def test_over_limit_xml_request_gets_429_with_error_body
    travel_to Time.utc(2026, 1, 1, 12, 0, 0) do
      3.times { get '/users/current.xml', :headers => {'X-Redmine-API-Key' => @token.value} }
      assert_response :too_many_requests
      assert_includes response.body, I18n.t(:error_api_rate_limit_exceeded)
    end
  end

  def test_429_message_is_localized_to_the_request_language
    I18n.backend.store_translations(:fr, :error_api_rate_limit_exceeded => 'RATE_LIMIT_IN_FRENCH')
    Redmine::ApiRateLimiter.anonymous_limit = 1

    with_settings :force_default_language_for_anonymous => '0' do
      travel_to Time.utc(2026, 1, 1, 12, 0, 0) do
        # Anonymous caller so set_localization honours Accept-Language.
        2.times { get '/users/current.json', :headers => {'Accept-Language' => 'fr'} }
        assert_response :too_many_requests
        assert_includes response.body, 'RATE_LIMIT_IN_FRENCH',
                        'the 429 body must use the request locale, not the default'
      end
    end
  end
end
