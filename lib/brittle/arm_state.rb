# frozen_string_literal: true

module Brittle
  class ArmState
    attr_reader :fd_before, :fd_after

    def initialize
      @armed = false
    end

    def armed? = @armed

    def transition(path, fd_count: nil)
      case path
      when ARM_PATH
        @armed = true
        @fd_before = fd_count
        :armed
      when DISARM_PATH
        @armed = false
        @fd_after = fd_count
        :disarmed
      end
    end

    def fd_leak? = @fd_before && @fd_after ? @fd_after > @fd_before : false
  end
end
