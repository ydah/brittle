# frozen_string_literal: true

require "etc"

module Brittle
  module Doctor
    module_function

    def check(output: $stdout)
      output.puts "ruby: #{RUBY_VERSION}"
      output.puts "kernel: #{Etc.uname.fetch(:release)}"
      output.puts "arch: #{Etc.uname.fetch(:machine)}"

      unless RUBY_PLATFORM.include?("linux")
        output.puts "seccomp: unsupported (Linux only)"
        return false
      end

      require "seccomp/notify"
      features = Seccomp::Notify.features
      output.puts "features: #{features.map { |name, enabled| "#{name}=#{enabled}" }.join(" ")}"
      features[:user_notif] && features[:continue]
    rescue LoadError, StandardError => error
      output.puts "seccomp: unavailable (#{error.message})"
      false
    end
  end
end
