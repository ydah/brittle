# frozen_string_literal: true

require "etc"
require "fileutils"
require "json"
require "rbconfig"

module Brittle
  class Journal
    SCHEMA_VERSION = 1

    attr_reader :data

    def initialize(scenario:, harness:, injections:, status:, stdout:, stderr:, timed_out:, arm_state:, artifacts:, command:)
      @scenario = scenario.to_h
      @injections = injections
      @data = {
        schema_version: SCHEMA_VERSION,
        scenario: @scenario,
        environment: {ruby: RUBY_VERSION, kernel: Etc.uname.fetch(:release), arch: Etc.uname.fetch(:machine)},
        harness: harness,
        injections: injections,
        result: result(status, stdout, stderr, timed_out, arm_state, artifacts),
        reproduce: command
      }.compact
    end

    def write(path)
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, JSON.pretty_generate(@data) << "\n")
      path
    end

    private

    def result(status, stdout, stderr, timed_out, arm_state, artifacts)
      expected = stdout.lines.filter_map do |line|
        match = line.match(/\AOK:([^:\n]+):(\d+)(?::([0-9a-f]{64}))?\s*\z/)
        [match[1], {size: Integer(match[2]), sha256: match[3]}] if match
      end.to_h
      artifacts.each do |name, details|
        next unless expected.key?(name)

        details[:expected_size] = expected[name][:size]
        details[:expected_sha256] = expected[name][:sha256] if expected[name][:sha256]
        details[:truncated] = details[:size] < expected[name][:size]
        details[:mismatched] = details[:size] != expected[name][:size] ||
          expected[name][:sha256] && details[:sha256] != expected[name][:sha256]
      end
      (expected.keys - artifacts.keys).each { |name| artifacts[name] = {missing: true, expected_size: expected[name][:size]} }

      {
        exit_status: status&.exitstatus,
        signal: status&.termsig,
        stdout: stdout,
        stderr: stderr,
        verdict: verdict(status, stdout, timed_out, arm_state, artifacts),
        fd_leak: arm_state.fd_leak?,
        fd_counts: {
          before: arm_state.fd_before,
          after: arm_state.fd_after,
          delta: arm_state.fd_before && arm_state.fd_after ? arm_state.fd_after - arm_state.fd_before : nil
        }.compact,
        artifacts: artifacts
      }.compact
    end

    def verdict(status, stdout, timed_out, arm_state, artifacts)
      return "hang" if timed_out
      return "leak" if arm_state.fd_leak?
      return "swallowed" if artifacts.values.any? { |artifact| artifact[:missing] } || stdout.start_with?("SWALLOWED:")
      return "corrupt" if artifacts.values.any? { |artifact| artifact[:mismatched] } || stdout.start_with?("CORRUPT:")
      return "crash" unless status&.success?
      return "expected" if stdout.start_with?("EXPECTED:")

      error = stdout[/^ERR:((?:\w+::)*\w+):/, 1]
      return expected_error?(error) ? "expected" : "crash" if error
      "expected"
    end

    def expected_error?(error)
      return false unless error

      errno = error.delete_prefix("Errno::")
      @injections.any? { |injection| injection[:returned].to_s == errno }
    end
  end
end
