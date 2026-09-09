# frozen_string_literal: true

require "json"
require "optparse"
require "shellwords"
require_relative "../brittle"
require_relative "doctor"

module Brittle
  module CLI
    module_function

    def start(argv = ARGV, output: $stdout, error: $stderr)
      case argv.shift
      when "doctor"
        Doctor.check(output:) ? 0 : 1
      when "run"
        run(argv, output:)
      when "sweep"
        sweep(argv, output:)
      when "report"
        report(argv, output:)
      when "reproduce"
        reproduce(argv, output:)
      else
        error.puts usage
        1
      end
    rescue Error, JSON::ParserError, OptionParser::ParseError, SystemCallError, ArgumentError => exception
      error.puts "brittle: #{exception.message}"
      1
    end

    def run(argv, output:)
      command = ["brittle", "run", *argv]
      options, harness = parse_run_options(argv)
      journal = Runner.new(harness, scenario(options), timeout: options[:timeout], command:).run
      path = journal.write(options[:journal] || journal_path(harness, options))
      result = journal.data.fetch(:result)
      output.write(result.fetch(:stdout))
      output.puts "verdict: #{result.fetch(:verdict)}"
      output.puts "journal: #{path}"
      0
    end

    def sweep(argv, output:)
      options, harness = parse_run_options(argv, sweep: true)
      options.fetch(:at).each do |at|
        run_options = options.merge(at:, journal: nil)
        command = reproduce_command(harness, run_options)
        journal = Runner.new(harness, scenario(run_options), timeout: options[:timeout], command:).run
        journal.write(journal_path(harness, run_options))
        result = journal.data.fetch(:result)
        detail = result.fetch(:stdout).lines.grep(/\A(?:OK|ERR|EXPECTED|CORRUPT|SWALLOWED):/).last&.strip
        output.puts ["at=#{at}", result.fetch(:verdict), detail].compact.join("  ")
      end
      0
    end

    def report(argv, output:)
      directory = argv.shift or raise ArgumentError, "usage: brittle report RESULTS_DIR"
      raise ArgumentError, "unexpected arguments: #{argv.join(" ")}" unless argv.empty?

      paths = Dir.glob(File.join(directory, "*.json")).sort
      raise ArgumentError, "no journals found in #{directory}" if paths.empty?

      paths.each do |path|
        journal = JSON.parse(File.read(path))
        result = journal.fetch("result")
        output.puts [File.basename(path), result.fetch("verdict"), "exit=#{result["exit_status"]}"].join("  ")
      end
      0
    end

    def reproduce(argv, output:)
      path = argv.shift or raise ArgumentError, "usage: brittle reproduce JOURNAL"
      raise ArgumentError, "unexpected arguments: #{argv.join(" ")}" unless argv.empty?

      command = JSON.parse(File.read(path)).fetch("reproduce")
      output.puts Shellwords.join(command)
      0
    end

    def parse_run_options(argv, sweep: false)
      options = {timeout: 10}
      parser = OptionParser.new do |opts|
        opts.on("--inject SYSCALL", "--syscall SYSCALL") { |value| options[:syscall] = value.to_sym }
        opts.on("--errno NAME") { |value| options[:errno] = errno(value) }
        opts.on("--return-value INTEGER", Integer) { |value| options[:return_value] = value }
        opts.on("--at SELECTOR") { |value| options[:at] = sweep ? occurrence_range(value) : occurrences(value) }
        opts.on("--every INTEGER", Integer) { |value| options[:every] = value }
        opts.on("--probability NUMBER", Float) { |value| options[:probability] = value }
        opts.on("--seed INTEGER", Integer) { |value| options[:seed] = value }
        opts.on("--fd-path PATTERN") { |value| options[:when_fd_path] = value }
        opts.on("--path PATTERN") { |value| options[:when_path] = value }
        opts.on("--port PORT", Integer) { |value| options[:port] = value }
        opts.on("--timeout SECONDS", Float) { |value| options[:timeout] = value }
        opts.on("--journal PATH") { |value| options[:journal] = value } unless sweep
      end
      parser.parse!(argv)
      harness = argv.shift or raise OptionParser::MissingArgument, "HARNESS"
      raise OptionParser::InvalidArgument, "unexpected arguments: #{argv.join(" ")}" unless argv.empty?
      raise OptionParser::MissingArgument, "--inject/--syscall" unless options[:syscall]
      if options[:errno].nil? == options[:return_value].nil?
        raise OptionParser::InvalidArgument, "choose exactly one of --errno or --return-value"
      end
      if sweep
        raise OptionParser::MissingArgument, "--at FIRST..LAST" unless options[:at].is_a?(Range)
        raise OptionParser::InvalidArgument, "sweep only supports --at" if options[:every] || options[:probability]
      else
        options[:at] ||= 1 unless options[:every] || options[:probability]
      end

      [options, harness]
    end

    def scenario(options)
      Scenario.new.inject(options.fetch(:syscall), **options.slice(
        :errno, :return_value, :at, :every, :probability, :seed, :when_fd_path, :when_path, :port
      ))
    end

    def errno(value)
      Errno.const_get(value.delete_prefix("Errno::"), false)
    rescue NameError
      raise OptionParser::InvalidArgument, "unknown errno: #{value}"
    end

    def occurrences(value)
      value.split(",").map { |item| Integer(item, 10) }
    rescue ArgumentError
      raise OptionParser::InvalidArgument, "--at must be a positive integer or comma-separated list"
    end

    def occurrence_range(value)
      match = value.match(/\A(\d+)\.\.(\d+)\z/)
      raise OptionParser::InvalidArgument, "--at must be FIRST..LAST" unless match

      first, last = match.captures.map { |item| Integer(item, 10) }
      raise OptionParser::InvalidArgument, "--at range must be ascending and positive" unless first.positive? && first <= last

      first..last
    end

    def journal_path(harness, options)
      action = options[:errno]&.name&.delete_prefix("Errno::") || "return-#{options[:return_value]}"
      at = Array(options[:at]).join("-")
      timestamp = Time.now.strftime("%Y%m%d-%H%M%S-%6N")
      File.join("results", "#{File.basename(harness, ".rb")}-#{options.fetch(:syscall)}-#{action}-#{at}-#{timestamp}.json")
    end

    def reproduce_command(harness, options)
      command = ["brittle", "run", harness, "--inject", options.fetch(:syscall).to_s]
      command.concat(options[:errno] ? ["--errno", options[:errno].name.delete_prefix("Errno::")] : ["--return-value", options[:return_value].to_s])
      command.concat(["--at", options.fetch(:at).to_s])
      command.concat(["--fd-path", options[:when_fd_path]]) if options[:when_fd_path]
      command.concat(["--path", options[:when_path]]) if options[:when_path]
      command.concat(["--port", options[:port].to_s]) if options[:port]
      command.concat(["--timeout", options[:timeout].to_s]) if options[:timeout] != 10
      command
    end

    def usage
      <<~USAGE
        usage:
          brittle doctor
          brittle run HARNESS --inject SYSCALL --errno NAME --at N
          brittle sweep HARNESS --syscall SYSCALL --errno NAME --at FIRST..LAST
          brittle report RESULTS_DIR
          brittle reproduce JOURNAL
      USAGE
    end
  end
end
