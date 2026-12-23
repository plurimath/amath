# frozen_string_literal: true

module Amath
  # The operating state of a Ractor that is not global read-only content.
  #
  # Context::Runtime is the per-Ractor state shared by the Ractor's threads:
  # the artifact cache, the artifact-path override and the native extension
  # state. A Context is the per-thread, per-scope view over that Runtime,
  # holding the last-engine observation. Contexts are never shared between
  # Ractors; a worker starts from the artifact path the main Ractor
  # published.
  class Context
    SCOPE_KEY = :amath_context_scope
    CONTEXT_KEY = :amath_default_context
    RUNTIME_KEY = :amath_runtime
    DEFAULT_LOCK = Mutex.new

    class Runtime
      attr_reader :cache
      attr_accessor :artifact_path, :native_state

      def initialize(artifact_path: nil)
        @artifact_path = artifact_path || Amath::DEFAULT_ARTIFACT_PATH
        @cache = {}
        @native_state = nil
      end
    end

    class << self
      # The Context in effect: the innermost Context.with binding, else the
      # thread's default Context.
      def current
        Thread.current[SCOPE_KEY] || default
      end

      def with(context)
        previous = Thread.current[SCOPE_KEY]
        Thread.current[SCOPE_KEY] = context
        yield context
      ensure
        Thread.current[SCOPE_KEY] = previous
      end

      def default
        Thread.current[CONTEXT_KEY] ||= new(ractor_runtime)
      end

      def main_ractor?
        !defined?(Ractor) || Ractor.current == Ractor.main
      end

      # The per-Ractor Runtime: shared by the Ractor's threads. A worker's
      # starts from the artifact path the main Ractor published.
      def ractor_runtime
        if main_ractor?
          DEFAULT_LOCK.synchronize { @runtime ||= Runtime.new }
        else
          Ractor.current[RUNTIME_KEY] ||=
            Runtime.new(artifact_path: @published_artifact_path)
        end
      end

      # Explicitly useful and safe sharing: the artifact-path override, for
      # workers spawned afterwards.
      def publish_snapshot!(artifact_path)
        @published_artifact_path = artifact_path
        nil
      end
    end

    attr_reader :runtime
    attr_accessor :last_engine

    def initialize(runtime = nil)
      @runtime = runtime || Runtime.new
      @last_engine = nil
    end

    def cache
      runtime.cache
    end

    def artifact_path
      runtime.artifact_path
    end

    def artifact_path=(value)
      runtime.artifact_path = value
    end

    def native_state
      runtime.native_state
    end

    def native_state=(value)
      runtime.native_state = value
    end
  end
end
