# frozen_string_literal: true

require_relative "brittle/version"
require_relative "brittle/marker"
require_relative "brittle/matcher"
require_relative "brittle/injection"
require_relative "brittle/scenario"
require_relative "brittle/arm_state"
require_relative "brittle/journal"
require_relative "brittle/runner"

module Brittle
  class Error < StandardError; end

  def self.scenario(&block)
    Scenario.new(&block)
  end
end
