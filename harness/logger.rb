# frozen_string_literal: true

require "brittle/marker"
require "logger"

logger = nil
Brittle.arm!
result = begin
  logger = Logger.new(File.join(ENV.fetch("BRITTLE_SANDBOX"), "app.log"))
  logger.info("hello from brittle")
  logger.close
  "OK:logger"
rescue => error
  "ERR:#{error.class}:#{error.message}"
ensure
  logger&.close
  Brittle.disarm!
end
puts result
