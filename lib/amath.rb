# frozen_string_literal: true

require "parsanol"

# AsciiMath parser backed by a compiled Parsanol (PARG) grammar artifact.
#
# See docs/parser-contract.adoc for the full contract.
module Amath
  autoload :VERSION, "amath/version"
  autoload :Error, "amath/errors"
  autoload :ParseError, "amath/errors"
  autoload :NestingTooDeep, "amath/errors"
  autoload :ArtifactError, "amath/errors"
  autoload :EngineUnavailable, "amath/errors"
  autoload :NativeRecursionLimit, "amath/errors"
  autoload :Artifact, "amath/artifact"
  autoload :Context, "amath/context"
  autoload :Native, "amath/native"
  autoload :Configuration, "amath/configuration"
  autoload :Engine, "amath/engine"
  autoload :ErrorPosition, "amath/error_position"
  autoload :Parser, "amath/parser"
  autoload :Renester, "amath/renester"
  autoload :RawTree, "amath/raw_tree"
  autoload :Model, "amath/model"
  autoload :Symbols, "amath/symbols"
  autoload :Pma, "amath/pma"

  # Decimal marker => artifact entry name.
  DECIMAL_ENTRIES = Configuration::DECIMAL_ENTRIES
  ENGINES = Configuration::ENGINES
  DIALECTS = Configuration::DIALECTS
  THREAD_NATIVE_DEPTH = Configuration::THREAD_NATIVE_DEPTH
  OPENING = Configuration::OPENING
  CLOSING = Configuration::CLOSING
  DEFAULT_ARTIFACT_PATH = Configuration::DEFAULT_ARTIFACT_PATH

  module_function

  # Per-Ractor operating state: the artifact cache, the native-extension
  # state, the artifact-path override and the last engine that ran. Never
  # shared between Ractors (see Amath::Context).
  def local_cache
    Context.current.cache
  end

  # Parse +input+ and return its raw tree, exactly as amath 0.1 did: a
  # Hash/Array tree with Parsanol::Slice leaves (a plain "" for empty input),
  # or an Amath::ParseError for rejected input. This is the released 0.1
  # contract (plurimath 0.11.x depends on it through "~> 0.1") and does not
  # change; the typed model is Amath.parse_model.
  def parse(input, decimal: ".", engine: :auto)
    Parser.raw(input, decimal: decimal, engine: engine)
  end

  # Parse +input+ and return its typed model (see docs/parser-contract.adoc).
  #
  # dialect: :legacy (the default) reads dialect L and returns an
  # Amath::Model::Document; empty input is a Document whose expression is
  # nil. dialect: :pma reads pma (plurimath docs/pma.adoc) with its own
  # artifact and returns an Amath::Model::PmaDocument; a refusal is an
  # Amath::ParseError with a #category. Any other dialect is an
  # ArgumentError, raised before an artifact is loaded.
  #
  # The engine that ran is available afterwards from Amath.last_engine.
  def parse_model(input, dialect: :legacy, decimal: ".", engine: :auto)
    case dialect
    when :legacy then Parser.model(input, decimal: decimal, engine: engine)
    when :pma then Pma.parse(input, decimal: decimal, engine: engine)
    else
      raise ArgumentError,
            "unknown dialect #{dialect.inspect} (use #{DIALECTS.map(&:inspect).join(', ')})"
    end
  end

  # Parse +input+ and return the bound attribute hash the typed model of
  # dialect L is built from:
  #
  #   { expression: <Hash with String keys> | nil, decimal: <marker> }
  #
  # +Amath::Model::Document.new(**Amath.parse_bound(input))+ describes the
  # same document as +Amath.parse_model(input)+ without materializing the
  # model objects. Keys under :expression are the capture names of the
  # normalized grammar and values are Strings (the matched text), Arrays
  # and Hashes (docs/parser-contract.adoc). Empty input is expression nil.
  # The engine that ran is available afterwards from Amath.last_engine.
  def parse_bound(input, decimal: ".", engine: :auto)
    Parser.bound(input, decimal: decimal, engine: engine)
  end

  # The engine (:native or :ruby) that produced the result (tree or
  # rejection) of the last Amath.parse or Amath.parse_model call on the
  # current context that reached the parser; nil before any parse. Under
  # engine: :auto this is :ruby when the native engine hit its recursion
  # limit and amath reran the input on the Ruby engine.
  def last_engine
    Engine.last_engine
  end

  def native_available?
    Engine.native_available?
  end

  def artifact_path
    Context.current.artifact_path
  end

  # Point Amath at another artifact (mainly for tests). Clears the cache so
  # the next parse loads it. The override is published for workers spawned
  # afterwards.
  def artifact_path=(path)
    value = path.to_s.dup.freeze
    Context.current.artifact_path = value
    Context.publish_snapshot!(value) if Context.main_ractor?
    local_cache.delete(:artifact)
  end

  # The loaded Parsanol::PARG::Artifact, loaded and verified once per Ractor.
  def artifact
    local_cache[:artifact] ||= Artifact.new(artifact_path)
    local_cache[:artifact].fetch
  end

  # The artifact's declared Ruby bindings, paired with #artifact.
  def bindings
    local_cache[:artifact] ||= Artifact.new(artifact_path)
    local_cache[:artifact].bindings
  end
end

# Installs a hook into Parsanol at load time, so it is required, not
# autoloaded.
