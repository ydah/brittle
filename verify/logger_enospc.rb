# frozen_string_literal: true

require "logger"

directory = ARGV.fetch(0) { abort "usage: ruby verify/logger_enospc.rb FULL_FILESYSTEM" }
log_path = File.join(directory, "app.log")
fill_path = File.join(directory, "fill")

begin
  File.open(fill_path, "wb") { |file| loop { file.syswrite("x" * 4096) } }
  abort "failed to fill filesystem"
rescue Errno::ENOSPC
  attempts = 5
  before = Dir.children("/proc/self/fd").length
  failures = attempts.times.count do
    Logger.new(log_path)
    false
  rescue Errno::ENOSPC
    File.unlink(log_path) if File.exist?(log_path)
    true
  end
  after = Dir.children("/proc/self/fd").length

  puts "logger=#{Logger::VERSION} failures=#{failures} fd_before=#{before} fd_after=#{after} delta=#{after - before}"
  abort "expected one leaked fd per failed initialization" unless failures == attempts && after - before == attempts
end
