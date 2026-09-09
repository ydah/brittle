# frozen_string_literal: true

require "digest"
require "fileutils"
require "rbconfig"
require "tmpdir"

module Brittle
  class Runner
    def initialize(harness, scenario, timeout: 10, command: nil)
      raise ArgumentError, "timeout must be positive" unless timeout.is_a?(Numeric) && timeout.positive?

      @harness = File.expand_path(harness)
      @scenario = scenario
      @timeout = timeout
      @command = command
    end

    def run
      require "seccomp/notify"
      raise Error, "seccomp user notification with CONTINUE is unavailable" unless Seccomp::Notify.features[:continue]
      raise ArgumentError, "harness not found: #{@harness}" unless File.file?(@harness)

      Dir.mktmpdir("brittle-") { |sandbox| supervise(sandbox) }
    end

    private

    def supervise(sandbox)
      stdout_reader, stdout_writer = IO.pipe
      stderr_reader, stderr_writer = IO.pipe
      syscalls = @scenario.notify_syscalls
      policy = Seccomp::Notify::Policy.new { notify(*syscalls) }
      supervisor = Seccomp::Notify.spawn(policy) do
        stdout_reader.close
        stderr_reader.close
        STDOUT.reopen(stdout_writer)
        STDERR.reopen(stderr_writer)
        stdout_writer.close
        stderr_writer.close
        ENV["BRITTLE_SANDBOX"] = sandbox
        ports = @scenario.injections.filter_map(&:port).uniq
        ENV["BRITTLE_PORT"] = ports.first.to_s if ports.one?
        exec(RbConfig.ruby, "-I", File.expand_path("..", __dir__), @harness)
      end
      stdout_writer.close
      stderr_writer.close
      stdout_thread = Thread.new { stdout_reader.read }
      stderr_thread = Thread.new { stderr_reader.read }

      arm_state = ArmState.new
      injections = []
      errors = []
      started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      handler = request_handler(arm_state, injections, started_at)
      syscalls.each { |syscall| supervisor.on(syscall, &handler) }
      supervisor.on_error { |error, _request| errors << error.full_message(highlight: false, order: :top) }

      timed_out = false
      watchdog = Thread.new do
        sleep(@timeout)
        timed_out = true
        Process.kill("KILL", supervisor.target_pid)
      rescue Errno::ESRCH
        nil
      end
      begin
        status = supervisor.run
      ensure
        watchdog.kill
        watchdog.join
      end
      stderr = stderr_thread.value
      stderr = "#{stderr}#{errors.join("\n")}" unless errors.empty?
      Journal.new(
        scenario: @scenario,
        harness: @harness,
        injections:,
        status:,
        stdout: stdout_thread.value,
        stderr:,
        timed_out:,
        arm_state:,
        artifacts: collect_artifacts(sandbox),
        command: @command
      )
    ensure
      [stdout_reader, stdout_writer, stderr_reader, stderr_writer].compact.each { |io| io.close unless io.closed? }
    end

    def request_handler(arm_state, injections, started_at)
      lambda do |request|
        path = request.read_string(request.args[1]) if request.syscall == MARKER_SYSCALL
        transition = arm_state.transition(path, fd_count: fd_count(request.tid))
        if transition || !arm_state.armed?
          request.continue!(unsafe: true)
          next
        end

        injection = @scenario.match(request, path:)
        unless injection
          request.continue!(unsafe: true)
          next
        end

        injections << {
          seq: injection.matcher.count,
          syscall: request.syscall,
          tid: request.tid,
          returned: injection.returned,
          at_ms: ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000).round
        }
        injection.inject!(request)
      end
    end

    def fd_count(tid)
      Dir.children("/proc/#{tid}/fd").length
    rescue SystemCallError
      nil
    end

    def collect_artifacts(sandbox)
      Dir.glob("#{sandbox}/**/*", File::FNM_DOTMATCH).filter_map do |path|
        next unless File.file?(path)

        name = path.delete_prefix("#{sandbox}/")
        [name, {size: File.size(path), sha256: Digest::SHA256.file(path).hexdigest}]
      end.to_h
    end
  end
end
