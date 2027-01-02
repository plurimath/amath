# frozen_string_literal: true

module Amath
  # Checks the arguments of Amath.parse and Amath.parse_model, picks the artifact entry for the
  # decimal marker, hands the input to the engine and builds the model.
  module Parser
    module_function

    # The typed model (Amath::Model::Document) of +input+: the artifact's
    # declared binding (`root -> expression (any)`) gives the tree as plain
    # data, and lutaml builds the nested model from the declared
    # attribute types. Empty input is a Document without expression.
    def model(input, decimal:, engine:)
      entry, text, _legacy, bound_data, normalized = run_bound(input, decimal: decimal, engine: engine)
      return Model::Document.new(decimal: decimal) if text.empty?

      bound = bound_data || Amath.bindings.apply(entry, normalized)
      Model::Document.new(expression: bound.fetch(:expression), decimal: decimal)
    end

    # The bound attribute hash of +input+ (dialect L): the Document's
    # attributes before lutaml builds the model, as Amath.parse_bound
    # returns them. Empty input is expression nil.
    def bound(input, decimal:, engine:)
      entry, text, _legacy, bound_data, normalized = run_bound(input, decimal: decimal, engine: engine)
      return { expression: nil, decimal: decimal } if text.empty?

      bound = bound_data || Amath.bindings.apply(entry, normalized)
      { expression: bound.fetch(:expression), decimal: decimal }
    end

    # The legacy-shaped raw tree of +input+ (Hash/Array of Parsanol::Slice
    # leaves, or a plain "" for empty input), as amath 0.1 returned it; what
    # Amath.parse returns. See RawTree.
    def raw(input, decimal: ".", engine: :auto)
      _entry, _text, legacy, _bound_data, normalized = run(input, decimal: decimal, engine: engine)
      legacy || RawTree.legacy(normalized)
    end

    # amath 0.1's Parser.parse: the raw tree, with the same required keywords.
    def parse(input, decimal:, engine:)
      raw(input, decimal: decimal, engine: engine)
    end

    # [entry, input text, the finished legacy raw tree or nil, the engine's
    # bound data or nil, the normalized grammar tree or nil]. The native
    # tier's envelope carries the tree already unwrapped and renested and
    # the binding output bound; the Ruby engine reports the normalized
    # tree, which RawTree and the bindings finish here.
    def run(input, decimal:, engine:)
      run_for(input, decimal: decimal, engine: engine, bound_only: false)
    end

    # The same result shape for callers that read only the bound data
    # (parse_bound, parse_model): the native tier's bound-only reply skips
    # the raw and canonical trees.
    def run_bound(input, decimal:, engine:)
      run_for(input, decimal: decimal, engine: engine, bound_only: true)
    end

    def run_for(input, decimal:, engine:, bound_only:)
      entry = entry_for(decimal)
      text = normalize_input(input)
      mode = Engine.resolve(engine)
      if mode == :native
        return native_run(entry, text, decimal, fallback: engine == :auto,
                                                 bound_only: bound_only)
      end

      tree = Engine.run(Amath.artifact, entry, text, :ruby, fallback: engine == :auto)
      [entry, text, nil, nil, tree]
    end

    # The native tier's result: the amath-rs engine runs through the
    # magnus extension and reports the whole boundary in one envelope (the
    # tree, its legacy unwrapping and the bound data, with the refusal
    # policy AsciiMath's no-preprocessing offsets share), or only the bound
    # data when the caller reads nothing else. Input too deep for a worker
    # thread, or over the engine's recursion limit, reruns on the Ruby
    # engine under engine: :auto.
    def native_run(entry, text, decimal, fallback:, bound_only: false)
      if Engine.too_deep_for_native_thread?(text)
        Engine.record(:native)
        unless fallback
          raise Engine.native_too_deep(
            text, "nesting depth over #{Configuration::THREAD_NATIVE_DEPTH} off the main thread"
          )
        end

        return ruby_result(entry, text)
      end

      envelope = if bound_only
                   Amath::Native.bound_envelope(text, decimal)
                 else
                   Amath::Native.envelope(text, decimal)
                 end
      if (error = envelope["error"]) && native_refusal(error, text, entry, fallback)
        return ruby_result(entry, text)
      end

      Engine.record(:native)
      bound_data = { expression: envelope.fetch("bound").fetch("expression") }
      return [entry, text, nil, bound_data, nil] if bound_only

      tree = Amath::Native.raw_tree(envelope.fetch("legacy_tree"))
      [entry, text, tree, bound_data, nil]
    end

    # The engine's refusal: reruns on Ruby under +fallback+ when the
    # engine's recursion limit refused; invalid arguments and parse
    # refusals raise. Returns true when the caller reruns on Ruby.
    def native_refusal(error, text, entry, fallback)
      Engine.record(:native)
      case error.fetch("category")
      when "recursion_limit", "call_depth_limit"
        raise Engine.native_too_deep(text, "the engine's recursion limit") unless fallback

        true
      when "invalid_argument"
        raise ArgumentError, error.fetch("message")
      else
        raise Engine.native_parse_error(error, text, Amath.artifact, entry)
      end
    end

    # The pure-Ruby engine's result.
    def ruby_result(entry, text)
      tree = Engine.run(Amath.artifact, entry, text, :ruby, fallback: false)
      [entry, text, nil, nil, tree]
    end

    # The bundled grammar's entry rules put the whole expression under one
    # `root` capture, the capture its declared bindings read. The tree
    # Amath returns is the expression itself, as before that capture
    # existed. An artifact without the capture (test fixtures) is returned
    # unchanged.
    def unwrap_root(tree)
      return tree unless tree.instance_of?(Hash) && tree.size == 1 && tree.key?(:root)

      tree[:root]
    end

    def entry_for(decimal)
      Configuration::DECIMAL_ENTRIES.fetch(decimal) do
        raise ArgumentError,
              "unsupported decimal marker #{decimal.inspect} " \
              "(supported: #{Configuration::DECIMAL_ENTRIES.keys.map(&:inspect).join(', ')})"
      end
    end

    # +input+ as valid UTF-8, or an ArgumentError.
    def normalize_input(input)
      unless input.is_a?(String)
        raise ArgumentError,
              "input must be a String, got #{input.class}"
      end

      text = input.encoding == Encoding::UTF_8 ? input : input.encode(Encoding::UTF_8)
      unless text.valid_encoding?
        raise ArgumentError,
              "input is not valid UTF-8"
      end

      text
    rescue EncodingError => e
      raise ArgumentError, "input cannot be converted to UTF-8: #{e.message}"
    end
  end
end
