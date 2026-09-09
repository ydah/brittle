# frozen_string_literal: true

RSpec.describe Brittle::ArmState do
  it "only arms and disarms for marker paths" do
    state = described_class.new
    expect(state.transition("/tmp/other")).to be_nil
    expect(state).not_to be_armed

    expect(state.transition(Brittle::ARM_PATH, fd_count: 4)).to eq(:armed)
    expect(state).to be_armed

    expect(state.transition(Brittle::DISARM_PATH, fd_count: 5)).to eq(:disarmed)
    expect(state).not_to be_armed
    expect(state).to be_fd_leak
  end
end
