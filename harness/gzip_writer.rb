# frozen_string_literal: true

require "brittle/marker"
require "zlib"

payload = "gzip\n" * 4096
path = File.join(ENV.fetch("BRITTLE_SANDBOX"), "data.gz")
Brittle.arm!
result = begin
  Zlib::GzipWriter.open(path) { |gzip| gzip.write(payload) }
  raise "gzip content mismatch" unless Zlib::GzipReader.open(path, &:read) == payload

  "OK:gzip"
rescue => error
  "ERR:#{error.class}:#{error.message}"
ensure
  Brittle.disarm!
end
puts result
