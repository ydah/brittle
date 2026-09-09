# frozen_string_literal: true

RSpec.describe Brittle::Journal do
  Status = Struct.new(:exitstatus, :termsig) do
    def success? = exitstatus.zero?
  end

  def journal(stdout:, artifacts:)
    scenario = Brittle.scenario { inject :write, return_value: 2 }
    described_class.new(
      scenario:, harness: "example.rb", injections: [{returned: 2}], status: Status.new(0), stdout:, stderr: "",
      timed_out: false, arm_state: Brittle::ArmState.new, artifacts:, command: []
    ).data
  end

  it "detects an artifact with the wrong size" do
    data = journal(stdout: "OK:out.txt:5\n", artifacts: {"out.txt" => {size: 3, sha256: "x"}})
    expect(data.dig(:result, :verdict)).to eq("corrupt")
    expect(data.dig(:result, :artifacts, "out.txt", :truncated)).to be(true)
  end

  it "detects a missing expected artifact" do
    data = journal(stdout: "OK:out.txt:5\n", artifacts: {})
    expect(data.dig(:result, :verdict)).to eq("swallowed")
  end

  it "detects content corruption even when the size is unchanged" do
    expected = "a" * 64
    data = journal(stdout: "OK:out.txt:5:#{expected}\n", artifacts: {"out.txt" => {size: 5, sha256: "b" * 64}})
    expect(data.dig(:result, :verdict)).to eq("corrupt")
  end

  it "accepts a harness-specific expected error" do
    data = journal(stdout: "EXPECTED:Net::OpenTimeout:timed out\n", artifacts: {})
    expect(data.dig(:result, :verdict)).to eq("expected")
  end
end
