# frozen_string_literal: true

require "bundler/gem_tasks"
require "rspec/core/rake_task"

RSpec::Core::RakeTask.new(:spec)

# The native engine's extension: built for the running Ruby into
# lib/amath (rakelib/compile.rake). A no-op when no Rust toolchain is
# installed (extconf emits a stub Makefile); the pure-Ruby engine serves.
task default: %i[compile spec]
