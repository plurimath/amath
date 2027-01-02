# frozen_string_literal: true

RSpec.describe "Amath engine policy" do
  context "when the native extension is available" do
    # The native tier serves only the artifact it embeds (the bundled
    # production grammar); these examples parse the production grammar on
    # the native engine.
    before do
      require_native!
      Amath.artifact_path = Amath::DEFAULT_ARTIFACT_PATH
    end

    it "engine: :auto runs the native engine" do
      expect(Amath::Native).to receive(:parse_strict_json).and_call_original
      Amath::Parser.raw("sinh x")
      expect(Amath.last_engine).to eq(:native)
    end

    it "engine: :native runs the native engine" do
      expect(Amath::Native).to receive(:parse_strict_json).and_call_original
      Amath::Parser.raw("sinh x", engine: :native)
      expect(Amath.last_engine).to eq(:native)
    end

    it "engine: :ruby never calls the native engine" do
      expect(Amath::Native).not_to receive(:parse_strict_json)
      Amath::Parser.raw("sinh x", engine: :ruby)
      expect(Amath.last_engine).to eq(:ruby)
    end

    it "both engines return the same tree" do
      input = "text(a b) sin x_1.5"
      expect(Amath::Parser.raw(input, engine: :native)).to eq(Amath::Parser.raw(input, engine: :ruby))
    end

    it "parse_bound uses the bound-only native reply" do
      expect(Amath::Native).to receive(:parse_bound_json).and_call_original
      expect(Amath::Native).not_to receive(:parse_strict_json)
      input = "sum_(i=1)^n i^2"
      native = Amath.parse_bound(input, engine: :native)
      engine = Amath.last_engine
      ruby = Amath.parse_bound(input, engine: :ruby)
      expect(native).to eq(ruby)
      expect(engine).to eq(:native)
    end

    it "parse_model uses the bound-only native reply" do
      expect(Amath::Native).to receive(:parse_bound_json).and_call_original
      expect(Amath::Native).not_to receive(:parse_strict_json)
      input = "x_y"
      native = Amath.parse_model(input, engine: :native)
      engine = Amath.last_engine
      ruby = Amath.parse_model(input, engine: :ruby)
      expect(native).to eq(ruby)
      expect(engine).to eq(:native)
    end

    it "parse_bound native refusal matches the Ruby engine" do
      positions = lambda do |engine|
        Amath.parse_bound("αβ /", engine: engine)
      rescue Amath::ParseError => e
        [e.char_offset, e.byte_offset]
      end

      expect(positions.call(:native)).to eq([3, 5])
      expect(positions.call(:native)).to eq(positions.call(:ruby))
    end
  end

  context "when the native extension is unavailable" do
    before { allow(Amath::Native).to receive(:available?).and_return(false) }

    it "engine: :native raises EngineUnavailable instead of running Ruby" do
      expect(Amath::Native).not_to receive(:parse_strict_json)
      expect { Amath::Parser.raw("sinh x", engine: :native) }
        .to raise_error(Amath::EngineUnavailable, /native extension is not available/)
    end

    it "engine: :auto runs the Ruby engine" do
      expect(Amath::Native).not_to receive(:parse_strict_json)
      tree = Amath::Parser.raw("sinh x")
      expect(tree[:expr][:sequence][:unary][:unary_class].to_s).to eq("sinh")
      expect(Amath.last_engine).to eq(:ruby)
    end
  end

  it "keeps last_engine per thread" do
    Amath::Parser.raw("x", engine: :ruby)
    other = Thread.new { Amath.last_engine }.value
    expect(other).to be_nil
    expect(Amath.last_engine).to eq(:ruby)
  end
end
