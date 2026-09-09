# frozen_string_literal: true

require "brittle/marker"
require "digest"
require "tempfile"

payload = "tempfile\n" * 4096
file = nil
Brittle.arm!
result = begin
  file = Tempfile.create("brittle", ENV.fetch("BRITTLE_SANDBOX"))
  file.write(payload)
  file.flush
  file.close
  "OK:#{File.basename(file.path)}:#{payload.bytesize}:#{Digest::SHA256.hexdigest(payload)}"
rescue => error
  "ERR:#{error.class}:#{error.message}"
ensure
  file&.close
  Brittle.disarm!
end
puts result
