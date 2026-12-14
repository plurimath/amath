# frozen_string_literal: true

require "amath"

SPIKE_ARTIFACT = File.expand_path("fixtures/spike.json", __dir__)

module EngineHelpers
  # Native-engine examples run wherever Parsanol's extension loads. With
  # AMATH_REQUIRE_NATIVE=1 (set in CI) a missing extension fails instead of
  # skipping.
  def require_native!
    # The magnus extension, not the guarded native_available?: specs that
    # pointed artifact_path elsewhere run both legs on Ruby.
    return if Amath::Native.available?
    raise "the Amath native extension is unavailable" if ENV["AMATH_REQUIRE_NATIVE"] == "1"

    skip "the Amath native extension is unavailable on #{RUBY_PLATFORM}"
  end

  # The engine legs a spec runs. The native engine serves only the
  # artifact it embeds (the bundled production grammar); a spec that
  # pointed artifact_path elsewhere runs both legs on Ruby.
  def engines
    Amath.artifact_path == Amath::DEFAULT_ARTIFACT_PATH ? Amath::Configuration::ENGINES - [:auto] : [:ruby]
  end
end

RSpec.configure do |config|
  config.example_status_persistence_file_path = ".rspec_status"
  config.disable_monkey_patching!
  config.include EngineHelpers

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end

  config.before do
    Amath.artifact_path = SPIKE_ARTIFACT
  end
end
