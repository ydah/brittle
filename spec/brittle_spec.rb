# frozen_string_literal: true

RSpec.describe Brittle do
  it "has a version number" do
    expect(Brittle::VERSION).not_to be nil
  end

  unless RUBY_PLATFORM.include?("linux")
    it "reports unsupported seccomp on non-Linux systems" do
      output = StringIO.new
      expect(Brittle::Doctor.check(output:)).to be(false)
      expect(output.string).to include("seccomp: unsupported (Linux only)")
    end
  end
end
