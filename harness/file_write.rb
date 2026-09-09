# frozen_string_literal: true

require "brittle/marker"
require "digest"

payload = "file-write\n" * 4096
path = File.join(ENV.fetch("BRITTLE_SANDBOX"), "file-write.txt")
Brittle.arm!
result = begin
  File.write(path, payload)
  "OK:file-write.txt:#{payload.bytesize}:#{Digest::SHA256.hexdigest(payload)}"
rescue => error
  "ERR:#{error.class}:#{error.message}"
ensure
  Brittle.disarm!
end
puts result
