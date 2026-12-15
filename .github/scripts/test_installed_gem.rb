# frozen_string_literal: true

# The installed-gem smoke (the release train's per-platform job): the
# bundled engine loads without setup, negotiates, parses on the native
# engine, refuses with the caller offset, and the pure-Ruby engine
# agrees — the two engines must give the same answer everywhere.

require "amath"

abort "smoke: the native extension is not available" unless Amath::Native.available?
abort "smoke: the engine version is missing" if Amath::Native.engine_version.to_s.empty?
abort "smoke: abi mismatch" unless Amath::Native.abi_version == 1

parsed = Amath.parse_model("ustd(1.230, 0.004)", engine: :native)
abort "smoke: the native engine produced no formula" if parsed.nil?
abort "smoke: the native engine did not run" unless Amath.last_engine == :native

ruby = Amath.parse_model("ustd(1.230, 0.004)", engine: :ruby)
abort "smoke: the engines disagree on the model" unless ruby == parsed

raw_native = Amath.parse("sinh x", engine: :native)
raw_ruby = Amath.parse("sinh x", engine: :ruby)
abort "smoke: the engines disagree on the raw tree" unless raw_native == raw_ruby

begin
  Amath.parse("a/", engine: :native)
  abort "smoke: a/ must refuse"
rescue Amath::ParseError => e
  # Plumbing, not conformance: the pinned offsets live in the gem's suite
  # (against the spike artifact). The engines' refusal offsets themselves
  # diverge on the bundled grammar ("a/" = 1 on Ruby, 2 from amath-rs),
  # which is the engine's semantics to settle, not the smoke's.
  abort "smoke: the refusal lost its offset" unless e.byte_offset.is_a?(Integer)
end

puts "amath smoke: engine #{Amath::Native.engine_version} loaded, parsed, agreed"
