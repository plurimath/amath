# frozen_string_literal: true

RSpec.describe Amath::Native do
  describe ".raw_tree" do
    # The engine's legacy tree carries two slice wires: the grammar's
    # captures with line and column, and the slices unwrap and renest
    # merged or synthesized ({offset, length, value}). Both become
    # Parsanol::Slice leaves.
    def captured_wire
      { "expr" => { "sequence" => { "symbol" => captured_slice } } }
    end

    def captured_slice
      { "value" => "a", "line" => 1, "column" => 1, "offset" => 0,
        "length" => 1 }
    end

    def merged_slice
      { "offset" => 1, "length" => 2, "value" => "x+" }
    end

    def both_wires
      { "expr" => { "sequence" => captured_wire["expr"]["sequence"],
                    "expr" => merged_slice } }
    end

    it "converts a captured slice wire with line and column" do
      expect(described_class.raw_tree(captured_wire)[:expr][:sequence][:symbol])
        .to eq(Parsanol::Slice.new(0, "a"))
    end

    it "converts a merged slice wire without line and column" do
      expect(described_class.raw_tree({ "expr" => merged_slice })[:expr])
        .to eq(Parsanol::Slice.new(1, "x+"))
    end

    it "keeps the tree's keys in order around both wires" do
      expect(described_class.raw_tree(both_wires)[:expr].keys)
        .to eq(%i[sequence expr])
    end
  end
end
