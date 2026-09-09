# frozen_string_literal: true

require "brittle/marker"
require "digest"

payload = "syswrite\n" * 4096
path = File.join(ENV.fetch("BRITTLE_SANDBOX"), "syswrite.txt")
file = File.open(path, "w")
Brittle.arm!
result = begin
  remaining = payload
  remaining = remaining.byteslice(file.syswrite(remaining)..) until remaining.empty?
  file.close
  "OK:syswrite.txt:#{payload.bytesize}:#{Digest::SHA256.hexdigest(payload)}"
rescue => error
  "ERR:#{error.class}:#{error.message}"
ensure
  file.close unless file.closed?
  Brittle.disarm!
end
puts result
