# frozen_string_literal: true

RSpec.describe Brittle::Matcher do
  it "selects explicit occurrence numbers" do
    matcher = described_class.new(at: [2, 4])
    expect(Array.new(5) { matcher.match? }).to eq([false, true, false, true, false])
  end

  it "selects every nth occurrence" do
    matcher = described_class.new(every: 3)
    expect(Array.new(6) { matcher.match? }).to eq([false, false, true, false, false, true])
  end

  it "is deterministic for a probability and seed" do
    first = described_class.new(probability: 0.5, seed: 42)
    second = described_class.new(probability: 0.5, seed: 42)
    expect(Array.new(20) { first.match? }).to eq(Array.new(20) { second.match? })
  end

  it "requires a seed for probability matching" do
    expect { described_class.new(probability: 0.5) }.to raise_error(ArgumentError, /seed/)
  end
end
