require 'logger'
require 'minitest/autorun'
require 'active_support/core_ext/object/blank'
require_relative '../../lib/zebra_printer'

class ZebraPrinterWrappingTest < Minitest::Test
  def setup
    @label = ZebraPrinter::Label.new(616, 303)
  end

  def test_wraps_words_and_preserves_content
    text = 'Drug: A long medication name with directions after meals'
    lines = @label.wrapped_text_lines(text, 20)
    assert lines.all? { |line| line.length <= 20 }
    assert_equal text, lines.join(' ')
  end

  def test_splits_oversized_words_without_losing_or_duplicating_characters
    text = 'Drug: ' + ('A' * 85) + ' tablets'
    lines = @label.wrapped_text_lines(text, 20)
    assert lines.all? { |line| line.length <= 20 }
    assert_equal text.delete(' '), lines.join.delete(' ')
  end

  def test_exact_width_words_do_not_create_empty_or_duplicate_lines
    assert_equal ['A' * 20, 'B'], @label.wrapped_text_lines(('A' * 20) + ' B', 20)
  end

  def test_preserves_explicit_line_breaks_and_bounds_indented_lines
    lines = @label.wrapped_text_lines("Drug: medication\nDirections: take two tablets", 20, 3)
    assert_equal 'Drug: medication', lines.first
    assert lines.all? { |line| line.length <= 20 }
    assert_equal 'Drug:medicationDirections:taketwotablets', lines.join.delete(' ')
  end

  def test_printed_lines_stay_inside_label_even_with_oversized_column_width
    @label.draw_multi_text('Drug: ' + ('Medication' * 10), column_width: 2700)
    commands = @label.output.lines.grep(/^A/)
    assert_operator commands.length, :>, 1
    commands.each do |command|
      x = command[/^A(\d+)/, 1].to_i
      text = command[/"(.*)"/, 1]
      assert_operator x + text.length * 16, :<=, 591
    end
  end
end
