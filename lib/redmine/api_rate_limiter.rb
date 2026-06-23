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
      attr_writer :enabled, :limit, :window, :store

      # On everywhere except the test suite by default, so the thousands of
      # existing API tests are never throttled; tests opt in explicitly.
      # (Issue 02 sources these values from config/configuration.yml.)
      def enabled?
        return @enabled unless @enabled.nil?

        !Rails.env.test?
      end

      def limit
        @limit || DEFAULT_LIMIT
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
        @window = nil
        @store = nil
      end

      def add_request(caller_key)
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
