# frozen_string_literal: true

require_relative "lib/amath/version"

Gem::Specification.new do |spec|
  spec.name = "amath"
  spec.version = Amath::VERSION
  spec.authors = ["Ribose Inc."]
  spec.email = ["open.source@ribose.com"]

  spec.summary = "AsciiMath parser by Plurimath."
  spec.description = <<~DESCRIPTION
    AsciiMath parser that runs a compiled Parsanol grammar artifact and
    returns a typed AsciiMath model declared with LutaML Model. The
    native engine is the amath-rs crate through a magnus extension; the
    pure-Ruby Parsanol engine serves when the extension is absent. Used
    by Plurimath.
  DESCRIPTION

  spec.homepage = "https://github.com/plurimath/amath"
  spec.license = "BSD-2-Clause"

  spec.required_ruby_version = Gem::Requirement.new(">= 3.2.0")

  # What the gem reads at run time, its documentation, the extension the
  # ruby-platform gem compiles on install, and the Rust manifests that
  # build pins.
  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["lib/**/*.rb", "artifacts/**/*", "corpora/**/*.yml",
        "data/asciimath-symbols.json", "data/quantities.json", "grammars/asciimath.wrappers.json",
        "model/**/*", "docs/**/*", "ext/amath_native/**/*", "Cargo.toml", "Cargo.lock",
        "README.adoc", "LICENSE.md"]
      .reject { |f| File.directory?(f) }
      .reject { |f| f.include?("/target/") || f.start_with?("target/") }
  end

  # Rust extension
  spec.extensions = ["ext/amath_native/extconf.rb"]
  spec.require_paths = ["lib"]

  spec.add_dependency "asciiunits", "~> 0.1.10"
  spec.add_dependency "lutaml", "~> 0.12.48"
  spec.add_dependency "parsanol", "~> 1.7"
  # Required for the Rust extension
  spec.add_dependency "rb_sys", "~> 0.9.39"

  spec.metadata["rubygems_mfa_required"] = "true"
end
