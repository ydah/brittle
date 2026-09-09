# frozen_string_literal: true

module Brittle
  ARM_PATH = "/tmp/.brittle-arm"
  DISARM_PATH = "/tmp/.brittle-disarm"
  MARKER_SYSCALL = :newfstatat

  def self.arm! = File.exist?(ARM_PATH)
  def self.disarm! = File.exist?(DISARM_PATH)
end
