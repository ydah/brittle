# frozen_string_literal: true

require "brittle/marker"
require "csv"
require "digest"

rows = [["name", "value"], ["brittle", "1"], ["ruby", "2"]]
payload = rows.map { |row| CSV.generate_line(row) }.join
path = File.join(ENV.fetch("BRITTLE_SANDBOX"), "data.csv")
Brittle.arm!
result = begin
  CSV.open(path, "w") { |csv| rows.each { |row| csv << row } }
  "OK:data.csv:#{payload.bytesize}:#{Digest::SHA256.hexdigest(payload)}"
rescue => error
  "ERR:#{error.class}:#{error.message}"
ensure
  Brittle.disarm!
end
puts result
