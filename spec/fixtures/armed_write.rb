# frozen_string_literal: true

require "brittle/marker"

path = File.join(ENV.fetch("BRITTLE_SANDBOX"), "out.txt")
result = nil
Brittle.arm!
begin
  File.write(path, "hello")
  result = "OK:out.txt:5"
rescue => error
  result = "ERR:#{error.class}:#{error.message}"
ensure
  Brittle.disarm!
end
puts result
