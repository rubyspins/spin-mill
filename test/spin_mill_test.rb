require "spin_mill"

puts "version=#{SpinMill::VERSION}"
puts "init_count=#{SpinMill.init_count}"
puts "ascii=#{SpinMill.label("ruby")}"
puts "trimmed=#{SpinMill.label("  spinel  ")}"
puts "unicode=#{SpinMill.label("ルビー ruby")}"
puts "tags=#{SpinMill.join_tags(["ruby", "", "  ", "ルビー", nil, "native"])}"
puts "empty_tags=#{SpinMill.join_tags([])}"

begin
  SpinMill.label("   ")
  puts "blank_error=missed"
rescue ArgumentError => e
  puts "blank_error=#{e.message}"
end

begin
  SpinMill.label(nil)
  puts "nil_error=missed"
rescue ArgumentError => e
  puts "nil_error=#{e.message}"
end
