require 'logger'
require 'minitest/autorun'
require 'active_support/core_ext/object/blank'
require 'active_support/core_ext/object/inclusion'
require 'date'
require_relative '../../lib/zebra_printer'
require_relative '../../lib/misc'

class MiscPrepackLabelTest < Minitest::Test
  def test_long_prepack_directions_wrap_without_losing_text
    directions = 'Take two tablets by mouth three times a day after meals for seven days'
    label = ZebraPrinter::Label.new(616, 303)
    output = ZebraPrinter::StandardLabel.stub(:new, label) do
      Misc.create_dispensation_label('Test medication', 42, directions, '', Date.today,
        pack_id: 'PK-G0000083-1', bottle_id: 'G0000083',
        times: { morning: 2, afternoon: 2, evening: 2 },
        expiration_date: Date.new(2029, 11, 30))
    end
    commands = output.lines.grep(/^A/)
    start = commands.index { |line| line.include?('"Dir : ') }
    finish = commands.index { |line| line.include?('"2 - 2 - 2 - 0"') }
    direction_lines = commands[start...finish]
    texts = direction_lines.map { |line| line[/"(.*)"/, 1] }
    assert_operator texts.length, :>, 1
    assert texts.all? { |text| text.length <= 24 }
    assert_equal "Dir : #{directions}", texts.join(' ')
    assert_equal 1, direction_lines.map { |line| line.split(',')[3] }.uniq.length
    assert commands.any? { |line| line.include?('"QTY: 42"') }
    assert commands.any? { |line| line.include?('"Expiry: 30/11/2029"') }
    assert_equal 1, output.scan(/^P1$/).length
    assert_equal 1, output.scan(/^N$/).length
    barcode = output.lines.find { |line| line.start_with?('B') }.split(',')
    assert_equal '60', barcode[6]
    assert_operator barcode[1].to_i + 60, :<=, 277
  end

  def test_longer_content_scales_to_one_label_without_clipping
    directions = 'Take two tablets every morning and evening after meals for seven days and finish the full prescribed course'
    label = ZebraPrinter::Label.new(616, 303)
    output = ZebraPrinter::StandardLabel.stub(:new, label) do
      Misc.create_dispensation_label('Long medication name with strength 500mg', 42,
        directions, '', Date.today, pack_id: 'PK-G0000083-1', bottle_id: 'G0000083',
        times: { morning: 2, evening: 2 }, expiration_date: Date.new(2029, 11, 30))
    end
    assert_equal 1, output.scan(/^P1$/).length
    commands = output.lines.grep(/^A/)
    start = commands.index { |line| line.include?('"Dir : ') }
    finish = commands.index { |line| line.include?('"2 - 0 - 2 - 0"') }
    assert_equal "Dir : #{directions}", commands[start...finish].map { |line| line[/"(.*)"/, 1] }.join(' ')
    commands.each do |line|
      parts = line.split(',')
      char_width, char_height = { '1' => [10, 14], '2' => [12, 20], '3' => [14, 24] }.fetch(parts[3])
      assert_operator parts[0][1..].to_i + line[/"(.*)"/, 1].length * char_width, :<=, 591
      assert_operator parts[1].to_i + char_height, :<=, 293
    end
  end
end
