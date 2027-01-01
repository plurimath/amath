# frozen_string_literal: true

# Amath.parse_bound returns the bound attribute hash the typed dialect L
# Document is built from: the capture tree with String keys and plain
# values, without the LutaML model objects.
RSpec.describe "Amath.parse_bound" do
  before(:all) do
    Amath.artifact_path = Amath::DEFAULT_ARTIFACT_PATH
    @artifact = Amath.artifact
    @bindings = Amath.bindings
  end

  before do
    Amath.artifact_path = Amath::DEFAULT_ARTIFACT_PATH
    allow(Amath).to receive_messages(artifact: @artifact, bindings: @bindings)
  end

  def first_step(bound)
    bound[:expression]["expr"]["amath_chain"].first["amath_step"]
  end

  # The native engine serves only the bundled artifact; this file's
  # examples parse the spike (or their own) artifact on the Ruby engine.
  [:ruby].each do |engine|
    context "with engine: #{engine.inspect}" do
      before { require_native! if engine == :native }

      it "returns the Document's bound attributes with the decimal marker" do
        bound = Amath.parse_bound("x", engine: engine)
        expect(bound.keys).to eq(%i[expression decimal])
        expect(bound[:decimal]).to eq(".")
        expect(bound[:expression].keys).to eq(["expr"])
        expect(first_step(bound)["sequence"]["symbol"]["spelling"]).to eq("x")
        expect(Amath.last_engine).to eq(engine)
      end

      it "builds the same Document as parse_model from the bound attributes" do
        [
          "x_y",
          "sum_(i=1)^n i^2",
          "(a",
          "alpha -> (x)",
          '"uexp((1.50, 0.20)e-3, 2, 0.95, "unitsml(m)")"',
        ].each do |input|
          bound = Amath.parse_bound(input, engine: engine)
          from_bound = Amath::Model::Document.new(**bound)
          model = Amath.parse_model(input, engine: engine)
          expect(from_bound).to eq(model)
          expect(from_bound.decimal).to eq(model.decimal)
        end
      end

      it "returns expression nil for empty input" do
        expect(Amath.parse_bound("", engine: engine))
          .to eq({ expression: nil, decimal: "." })
      end

      {
        "." => "1.5",
        "," => "1,5",
        "٫" => "1٫5",
      }.each do |marker, input|
        it "keeps the number #{input.inspect} as written under decimal: #{marker.inspect}" do
          bound = Amath.parse_bound(input, decimal: marker, engine: engine)
          expect(bound[:decimal]).to eq(marker)
          expect(first_step(bound)["sequence"]["number"]).to eq(input)
        end
      end

      it "raises ParseError with byte and character positions" do
        expect { Amath.parse_bound("αβ /", engine: engine) }
          .to raise_error(Amath::ParseError) { |e| expect([e.char_offset, e.byte_offset]).to eq([3, 5]) }
      end
    end
  end

  describe "argument checks" do
    it "rejects non-String input" do
      expect { Amath.parse_bound(nil) }
        .to raise_error(ArgumentError, /must be a String/)
    end

    it "rejects an unknown decimal marker" do
      expect { Amath.parse_bound("1;5", decimal: ";") }
        .to raise_error(ArgumentError, /unsupported decimal marker ";"/)
    end
  end
end
