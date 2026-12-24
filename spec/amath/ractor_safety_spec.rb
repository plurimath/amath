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

  it "scopes Context.with and restores the previous context" do
    other = Amath::Context.new
    scoped = Amath::Context.with(other) { Amath::Context.current }

    expect([scoped, Amath::Context.current]).to eq([other, Amath::Context.default])
  end

  it "starts a worker Context from the published artifact path" do
    actual = ractor_value(Ractor.new { Amath::Context.default.artifact_path })

    expect(actual).to eq(Amath::DEFAULT_ARTIFACT_PATH)
  end

  it "keeps thread-local state to the Context's own scope" do
    Amath.parse("x", engine: :ruby)

    expect(Thread.current.keys.grep(/amath/)).to all(eq(:amath_default_context))
  end

  it "shares the bracket tables as read-only content" do
    tables = [Amath::OPENING, Amath::CLOSING]
    expect(tables.map { |table| Ractor.shareable?(table) }).to all(be(true))
  end

  it "reads the bracket tables in a worker" do
    actual = ractor_value(Ractor.new { [Amath::OPENING, Amath::CLOSING] })
    expect(actual).to eq([Amath::OPENING, Amath::CLOSING])
  end
end
