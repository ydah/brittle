# frozen_string_literal: true

RSpec.describe Brittle::Scenario do
  FakeRequest = Struct.new(:syscall, :tid, :args)

  class SocketRequest < FakeRequest
    def read_sockaddr(*) = Struct.new(:ip_port).new(8080)
  end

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

  it "accepts a numeric errno supported by seccomp-notify" do
    scenario = Brittle.scenario { inject :write, errno: Errno::ENOSPC::Errno }
    expect(scenario.to_h[:errno]).to eq(Errno::ENOSPC::Errno)
  end

  it "filters connect notifications by destination port" do
    scenario = Brittle.scenario { inject :connect, errno: Errno::ECONNREFUSED, port: 8080 }
    expect(scenario.match(SocketRequest.new(:connect, 1, [3, 4, 16]))).not_to be_nil
  end
end
