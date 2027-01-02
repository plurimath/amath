# frozen_string_literal: true

require "json"
require "parsanol"

module Amath
  # The MRI native tier: the platform gem's compiled extension defines the
  # transport queries and the parse requests on this module through magnus
  # (amath-rs's `ruby` feature); this Ruby side only reports availability
  # and turns the engine's JSON envelopes into the raw tree, the bound
  # model data and the errors the parser raises on purpose. When the
  # extension is absent (a source install without a Rust toolchain, or an
  # engine without C-extension support), the pure-Ruby Parsanol engine
  # serves instead — see Engine.
  module Native
    # The unwrapped legacy tree's slice wires (the JSON the engine emits):
    # {value, line, column, offset, length} for a slice the grammar
    # captured, and {offset, length, value} for a slice its unwrap and
    # renest merged or synthesized (Slice#+ and flattened repetitions).
    SLICE_KEYS = %w[column length line offset value].freeze
    COMPACT_SLICE_KEYS = %w[length offset value].freeze

    class << self
      # First call performs the lazy extension load: binding the statically
      # linked engine costs on startup, and `require "amath"` must stay
      # cheap for consumers that only configure up front.
      def available?
        native_load!
        extension_loaded?
      end

      def extension_loaded?
        native_load! == :loaded
      end

      # The engine's reply for +input+ (normalized caller UTF-8) at +decimal+:
      # the envelope Hash, with the refusal decoded when the engine refused.
      def envelope(input, decimal)
        native_load!
        # The legacy tree nests deeper than JSON.parse's default limit.
        JSON.parse(parse_strict_json(input, decimal), max_nesting: false)
      end

      # The engine's bound-only reply for +input+ at +decimal+: the envelope
      # Hash carrying just the declared Rust binding output, decoded like
      # #envelope. An extension that predates parse_bound_json answers with
      # the full envelope instead.
      def bound_envelope(input, decimal)
        native_load!
        return envelope(input, decimal) unless respond_to?(:parse_bound_json)

        JSON.parse(parse_bound_json(input, decimal), max_nesting: false)
      end

      # A tree from the engine's JSON: Hashes with symbol keys and
      # Parsanol::Slice leaves, the shape the pure-Ruby engine produces.
      # Iterative: the legacy tree nests as deep as a long chain is long
      # (the Ruby engine's own Renester is iterative for the same reason),
      # and a recursive conversion overflows the Ruby stack the pure-Ruby
      # engine does not.
      def raw_tree(value)
        root = tree_node(value)
        return root unless tree_container?(root)

        stack = [[value, root, tree_children(value), 0]]
        until stack.empty?
          frame = stack.last
          if frame[3] == frame[2].size
            stack.pop
            next
          end

          _source, built, children, index = frame
          key, raw = children[index]
          frame[3] = index + 1
          child = tree_node(raw)
          tree_attach(built, key, child)
          stack << [raw, child, tree_children(raw), 0] if tree_container?(child)
        end
        root
      end

      private

      def tree_container?(node)
        node.is_a?(Hash) || node.is_a?(Array)
      end

      def tree_attach(built, key, child)
        built.is_a?(Array) ? built << child : built[key] = child
      end

      def tree_node(value)
        case value
        when Hash
          keys = value.keys.sort
          if [SLICE_KEYS, COMPACT_SLICE_KEYS].include?(keys)
            Parsanol::Slice.new(value.fetch("offset"),
                                value.fetch("value").dup.force_encoding(Encoding::UTF_8))
          else
            {}
          end
        when Array then []
        else value
        end
      end

      def tree_children(value)
        case value
        when Hash then value.to_a.map { |key, item| [key.to_sym, item] }
        when Array then value.each_with_index.map do |item, index|
          [index, item]
        end
        else []
        end
      end

      def native_load!
        context = Amath::Context.current
        return context.native_state if context.native_state

        context.native_state = load_extension
      end

      # rake-compiler installs the extension under the running Ruby's
      # version directory; a source install puts it on the load path flat.
      def load_extension
        return :loaded if respond_to?(:parse_legacy_json)

        require "amath/#{RUBY_VERSION.split(".").take(2).join(".")}/amath_native"
        :loaded
      rescue LoadError
        begin
          require "amath/amath_native"
          :loaded
        rescue LoadError
          :unavailable
        end
      rescue StandardError => e
        unsafe = (defined?(Ractor::IsolationError) &&
                  e.is_a?(Ractor::IsolationError)) ||
                 (defined?(Ractor::UnsafeError) &&
                  e.is_a?(Ractor::UnsafeError))
        raise unless unsafe

        :unavailable
      end
    end

    # The transport functions (abi_version, engine_version,
    # parse_strict_json, parse_bound_json, parse_legacy_json,
    # parse_model_json, parse_pma_json) exist once the
    # extension loads, so the first reference to this module loads it; a
    # platform without the extension stays on the pure-Ruby engine.
    available?
  end
end
