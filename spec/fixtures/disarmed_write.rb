# frozen_string_literal: true

path = File.join(ENV.fetch("BRITTLE_SANDBOX"), "out.txt")
File.write(path, "hello")
puts "OK:out.txt:5"
