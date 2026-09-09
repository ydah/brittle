# frozen_string_literal: true

RSpec.describe Brittle::Runner, linux: true do
  let(:fixtures) { File.expand_path("fixtures", __dir__) }

  it "injects ENOSPC only after the arm marker" do
    scenario = Brittle.scenario { inject :write, errno: Errno::ENOSPC, at: 1 }
    journal = described_class.new(File.join(fixtures, "armed_write.rb"), scenario).run.data

    expect(journal.fetch(:injections).length).to eq(1)
    expect(journal.dig(:result, :stdout)).to start_with("ERR:Errno::ENOSPC:")
    expect(journal.dig(:result, :verdict)).to eq("expected")
  end

  it "never injects while disarmed" do
    scenario = Brittle.scenario { inject :write, errno: Errno::ENOSPC, every: 1 }
    journal = described_class.new(File.join(fixtures, "disarmed_write.rb"), scenario).run.data

    expect(journal.fetch(:injections)).to be_empty
    expect(journal.dig(:result, :stdout)).to eq("OK:out.txt:5\n")
  end

  it "detects a target that exceeds its timeout" do
    scenario = Brittle.scenario { inject :write, errno: Errno::ENOSPC }
    journal = described_class.new(File.join(fixtures, "hang.rb"), scenario, timeout: 0.1).run.data

    expect(journal.dig(:result, :verdict)).to eq("hang")
  end

  it "detects the Logger initialization descriptor leak" do
    scenario = Brittle.scenario { inject :write, errno: Errno::ENOSPC }
    harness = File.expand_path("../harness/logger.rb", __dir__)
    journal = described_class.new(harness, scenario).run.data

    expect(journal.dig(:result, :verdict)).to eq("leak")
    expect(journal.dig(:result, :fd_counts, :delta)).to eq(1)
  end
end
