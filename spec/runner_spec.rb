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
end
