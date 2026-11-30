require 'logger'
require 'minitest/autorun'
require 'active_support/core_ext/object/blank'
require 'date'
require_relative '../../lib/zebra_printer'
require_relative '../../lib/misc'

class InventoryLabelCopiesTest < Minitest::Test
  def test_existing_print_calls_default_to_one_copy
    assert_equal ['P1'], build_label.lines.grep(/^P/).map(&:strip)
  end

  def test_requested_copies_use_one_label_template_and_preserve_barcode
    [2, 5, 999].each do |copies|
      output = build_label(copies: copies)
      assert_equal ["P#{copies}"], output.lines.grep(/^P/).map(&:strip)
      assert_equal 1, output.scan(/^N$/).length
      assert_equal 1, output.lines.grep(/^B/).length
      assert_includes output, '"G0000083"'
    end
  end

  private

  def build_label(**options)
    ZebraPrinter::StandardLabel.stub(:new, ZebraPrinter::Label.new(616, 303)) do
      Misc.create_bottle_label('Lidocaine Hcl 2%', 'G0000083', Date.new(2029, 11, 30), **options)
    end
  end
end
