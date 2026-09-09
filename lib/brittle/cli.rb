# frozen_string_literal: true

require_relative "doctor"

module Brittle
  module CLI
    module_function

    def start(argv = ARGV, output: $stdout, error: $stderr)
      case argv.shift
      when "doctor"
        Doctor.check(output:) ? 0 : 1
      else
        error.puts "usage: brittle doctor"
        1
      end
    end
  end
end
