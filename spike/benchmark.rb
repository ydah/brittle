# frozen_string_literal: true

require "seccomp/notify"

iterations = Integer(ENV.fetch("ITERATIONS", "10000"))
measure = lambda do |&block|
  started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  block.call
  Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at
end

baseline = measure.call do
  File.open("/dev/null", "w") { |file| iterations.times { file.syswrite("x") } }
end

policy = Seccomp::Notify::Policy.new { notify :write }
notified = measure.call do
  supervisor = Seccomp::Notify.spawn(policy) do
    File.open("/dev/null", "w") { |file| iterations.times { file.syswrite("x") } }
  end
  supervisor.on(:write) { |request| request.continue! }
  supervisor.run
end

puts "iterations=#{iterations}"
puts "baseline_ms=#{(baseline * 1000).round(2)}"
puts "notified_ms=#{(notified * 1000).round(2)}"
puts "overhead_us_per_write=#{((notified - baseline) * 1_000_000 / iterations).round(2)}"
