# frozen_string_literal: true

require_relative "../spec_helper"

RSpec.describe "Ractor safety" do
  def ractor_value(ractor)
    ractor.respond_to?(:value) ? ractor.value : ractor.take
  end

  before do
    skip "Ractor is required" unless defined?(Ractor) && Ractor.respond_to?(:new)

    Amath.artifact_path = Amath::DEFAULT_ARTIFACT_PATH
  end

  it "parses legacy and pma input in a worker Ractor" do
    # Warm constants that the worker does not autoload on Ruby < 3.4.
    Amath.parse_model("x_y", engine: :ruby)
    Amath.parse_model("ustd(1.230, 0.004)", dialect: :pma, engine: :ruby)
    Amath.parse("x_y", engine: :ruby)

    actual = ractor_value(Ractor.new do
      legacy = Amath.parse_model("x_y", engine: :ruby)
      pma = Amath.parse_model("ustd(1.230, 0.004)", dialect: :pma,
                                                   engine: :ruby)
      raw = Amath.parse("x_y", engine: :ruby)
      [
        legacy.class.name,
        pma.class.name,
        raw.class.name,
        Amath.last_engine,
      ]
    end)

    expect(actual[0]).to eq("Amath::Model::Document")
    expect(actual[1]).to eq("Amath::Model::PmaDocument")
    expect(actual[2]).to eq("Hash")
    expect(actual[3]).to eq(:ruby)
  end
end
