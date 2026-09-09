# frozen_string_literal: true

RSpec.describe Brittle::Scenario do
  FakeRequest = Struct.new(:syscall, :tid, :args)

  it "matches only the configured syscall while counting candidates" do
    scenario = Brittle.scenario { inject :write, errno: Errno::ENOSPC, at: 2 }
    write = FakeRequest.new(:write, 1, [1])

    expect(scenario.match(FakeRequest.new(:read, 1, [0]))).to be_nil
    expect(scenario.match(write)).to be_nil
    expect(scenario.match(write).errno).to eq(Errno::ENOSPC)
  end

  it "documents emulated partial writes as unrealistic" do
    scenario = Brittle.scenario { inject :write, return_value: 10 }
    expect(scenario.to_h.dig(:realism, :realistic)).to be(false)
  end
end
