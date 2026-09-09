# frozen_string_literal: true

require "brittle/marker"
require "logger"

logger = nil
path = File.join(ENV.fetch("BRITTLE_SANDBOX"), "app.log")
message = "hello from brittle"
Brittle.arm!
result = begin
  logger = Logger.new(path)
  logger.info(message)
  logger.close
  File.read(path).include?(message) ? "OK:logger" : "CORRUPT:app.log:missing message"
rescue => error
  "ERR:#{error.class}:#{error.message}"
ensure
  logger&.close
  Brittle.disarm!
end
puts result
