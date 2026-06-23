# frozen_string_literal: true

module Redmine
  # Fixed-window API rate limiter.
  #
  # Counts requests per Caller into calendar-aligned windows
  # (bucket key = "<caller>:<window_start>") held in a swappable cache store.
  # The window resets implicitly: each wall-clock window uses a fresh key.
  #
  # The class-level methods are a thin, configurable façade used by the
  # controller and shared across requests; the instance does the counting.
  class ApiRateLimiter
    DEFAULT_LIMIT = 60
    DEFAULT_ANONYMOUS_LIMIT = 30
    DEFAULT_WINDOW = 60 # seconds

    Result = Struct.new(:limited, :limit, :remaining, :reset_at, :keyword_init => true) do
      def limited?
        limited
      end

      # Seconds the Caller should wait before retrying (for the Retry-After header).
      def retry_after(now = Time.now.to_i)
        [reset_at - now, 0].max
      end
    end

    class << self
      attr_writer :enabled, :limit, :anonymous_limit, :window, :store

      # Sourced from config/configuration.yml (Redmine::Configuration) with a
      # safe default: on everywhere except the test suite, so the thousands of
      # existing API tests are never throttled. Tests opt in explicitly.
      def enabled?
        return @enabled unless @enabled.nil?

        configured = Redmine::Configuration['api_rate_limit_enabled']
        configured.nil? ? !Rails.env.test? : configured
      end

      def limit
        return @limit if @limit

        (Redmine::Configuration['api_rate_limit_per_minute'] || DEFAULT_LIMIT).to_i
      end

      # Tighter limit for anonymous Callers (keyed by IP, which is shared and
      # spoofable, so treated as less trusted than an authenticated User).
      def anonymous_limit
        return @anonymous_limit if @anonymous_limit

        (Redmine::Configuration['api_rate_limit_anonymous_per_minute'] || DEFAULT_ANONYMOUS_LIMIT).to_i
      end

      def window
        @window || DEFAULT_WINDOW
      end

      # Process-wide counter store, shared across requests.
      def store
        @store ||= ActiveSupport::Cache::MemoryStore.new
      end

      def reset!
        @enabled = nil
        @limit = nil
        @anonymous_limit = nil
        @window = nil
        @store = nil
      end

      def add_request(caller_key, limit: self.limit)
        new(:limit => limit, :window => window, :store => store).add_request(caller_key)
      end
    end

    def initialize(limit:, window:, store:)
      @limit = limit
      @window = window
      @store = store
    end

    # Records one request for +caller_key+ and returns a Result describing
    # whether this request exceeds the limit for the current window.
    def add_request(caller_key)
      now = Time.now.to_i
      window_start = (now / @window) * @window
      key = "#{caller_key}:#{window_start}"

      count = @store.increment(key, 1, :expires_in => @window)
      # Some stores return nil when incrementing a missing key; seed it.
      count ||= (@store.write(key, 1, :expires_in => @window, :raw => true); 1)

      Result.new(
        :limited => count > @limit,
        :limit => @limit,
        :remaining => [@limit - count, 0].max,
        :reset_at => window_start + @window
      )
    end
  end
end
