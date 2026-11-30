#This module includes all functions that may come in handy to do avoid code repetitions

module Misc

  require "i18n"
  def calculate_check_digit(number)
    # This is Luhn's algorithm for checksums
    # http://en.wikipedia.org/wiki/Luhn_algorithm
    # Same algorithm used by PIH (except they allow characters)
    number = number.to_s
    number = number.split(//).collect { |digit| digit.to_i }
    parity = number.length % 2

    sum = 0
    number.each_with_index do |digit,index|
      luhn_transform = ((index + 1) % 2 == parity ? (digit * 2) : digit)
      luhn_transform = luhn_transform - 9 if luhn_transform > 9
      sum += luhn_transform
    end

    checkdigit = (sum * 9 )%10
    return checkdigit
  end

  def self.create_bottle_label(item, bottle_id, expiration_date, qty = nil)

    label = ZebraPrinter::StandardLabel.new
    label.font_size = 3
    label.font_horizontal_multiplier = 1
    label.font_vertical_multiplier = 1
    label.left_margin = 10
    label.bottom_margin = 140

    label.draw_multi_text("#{item}", column_width: 500)
    label.draw_multi_text("Quantity: #{qty}", column_width: 500) if qty.present?
    label.draw_multi_text("Exp: #{expiration_date.strftime('%m/%Y')}", column_width: 500)

    draw_label_barcode(label, bottle_id, "Inventory #: #{Misc.dash_formatter(bottle_id)}", height: 80)

    label.print(1)
  end

  def self.create_dispensation_label(item, quantity, directions, patient_name, date, pack_id:, bottle_id:, times: [], expiration_date:, pack_index: nil, total_packs: nil)

    label = ZebraPrinter::StandardLabel.new
    label.font_size = 3
    label.font_horizontal_multiplier = 1
    label.font_vertical_multiplier = 1
    label.left_margin = 10
    # Keep the working inventory label's starting position and printable width.
    # Reserve the bottom area before wrapping text so the barcode cannot spill
    # over the label edge when directions take more than one line.
    label.line_spacing = 2
    label.bottom_margin = 120
    text_column_width = label.width - label.x - label.right_margin
    label.left_margin = label.x

    # Format dose pattern directly from times hash
    if times.is_a?(Hash)
      dose_pattern = "#{times[:morning] || 0} - #{times[:afternoon] || 0} - #{times[:evening] || 0} - #{times[:night] || 0}"
    else
      dose_pattern = Misc.extract_dose_pattern(directions, times)
    end
    expiry_text = if expiration_date.blank? || expiration_date.to_s.strip.downcase.in?(%w[nil null])
      "Expiry: Unknown"
    else
      "Expiry: #{expiration_date.strftime('%d/%m/%Y')}"
    end

    if pack_id.to_s.start_with?("PK-")
      return create_single_prepack_label(label, item, quantity, directions,
                                        dose_pattern, expiry_text, pack_id)
    end

    label.draw_multi_text("Drug: #{item}", column_width: text_column_width)
    label.draw_multi_text("Dir : #{directions}", column_width: text_column_width)
    label.draw_multi_text(dose_pattern, column_width: text_column_width) if dose_pattern.present?
    label.draw_multi_text("QTY : #{quantity}", column_width: text_column_width)
    label.draw_multi_text(expiry_text, column_width: text_column_width)

    identifier = pack_id.presence || bottle_id.presence
    if identifier.present?
      caption = if identifier.start_with?("PK-")
        "Pack No : #{identifier}"
      elsif identifier.start_with?("RX-", "DISP-")
        "Dispensation #: #{identifier}"
      else
        "Inventory #: #{identifier}"
      end
      draw_label_barcode(label, identifier, caption, height: 60)
    end

    label.print(1)
  end

  def self.create_single_prepack_label(label, item, quantity, directions, dose_pattern, expiry_text, identifier)
    width = label.width - label.x - label.right_margin
    caption_lines = label.wrapped_text_lines("Pack No : #{identifier}", [width / 12, 1].max)
    top = 10
    # Reserve a 60-dot barcode, its gaps, caption lines and the bottom margin.
    footer_height = 4 + 60 + 10 + caption_lines.length * 22
    available_height = label.height - top - 26 - footer_height
    fields = ["Drug: #{item}", "Dir : #{directions}"]
    fields << dose_pattern if dose_pattern.present?
    fields << "QTY: #{quantity}"
    fields << expiry_text

    layout = [ [3, 14, 24], [2, 12, 20], [1, 10, 14] ].filter_map do |font, char_width, char_height|
      rows = fields.each_with_index.flat_map do |text, index|
        max_chars = [width / char_width, 1].max
        max_chars = [max_chars, 24].min if index == 1
        label.wrapped_text_lines(text, max_chars)
      end
      [font, char_height, rows] if rows.length * char_height <= available_height
    end.first
    raise ArgumentError, 'Prepack text is too long to fit on one label' unless layout

    font, line_height, rows = layout
    # Use a little of the spare bottom space for line gaps without changing
    # the font selected by the existing single-label layout.
    spare_height = label.height - top - 10 - footer_height - rows.length * line_height
    line_gap = rows.length > 1 ? [[spare_height / (rows.length - 1), 2].min, 0].max : 0
    y = top
    rows.each_with_index do |text, index|
      label.draw_text(text, label.x, y, 0, font, 1, 1, false)
      y += line_height
      y += line_gap if index < rows.length - 1
    end
    barcode_y = y + 4
    label.draw_barcode(label.x, barcode_y, 0, 1, 2, 3, 60, false, identifier)
    caption_y = barcode_y + 70
    caption_lines.each do |text|
      label.draw_text(text, label.x, caption_y, 0, 2, 1, 1, false)
      caption_y += 22
    end
    label.print(1)
  end
  private_class_method :create_single_prepack_label

  def self.draw_label_barcode(label, identifier, caption, height: 50)
    barcode_y = label.y + 4
    label.draw_barcode(label.x, barcode_y, 0, 1, 2, 3, height, false, identifier.to_s)
    label.y = barcode_y + height + 10
    label.bottom_margin = 26
    label.draw_multi_text(caption, font_size: 2,
                          font_horizontal_multiplier: 1, font_vertical_multiplier: 1,
                          column_width: label.width - label.x - label.right_margin)
  end
  private_class_method :draw_label_barcode

  def self.extract_dose_pattern(directions, times = [])
    return "" if directions.blank?

    normalized = directions.downcase.strip

    dose_match = normalized.match(/take\s+(\d+)/)
    dose = dose_match ? dose_match[1].to_i : 1

    pattern = {
      morning: 0,
      afternoon: 0,
      evening: 0,
      night: 0
    }

    if times.present?
      if times.is_a?(Hash)
        # times is already a dose_map hash
        times.each do |key, value|
          sym_key = key.to_sym
          if pattern.key?(sym_key)
            pattern[sym_key] = value
          end
        end
      else
        # times is an array of time strings
        times.each do |t|
          key = t.to_sym
          if pattern.key?(key)
            pattern[key] = dose
          end
        end
      end
    else
      # backward compatibility
      case normalized
      when /once a day|od/
        pattern[:morning] = dose
      when /twice a day|bd/
        pattern[:morning] = dose
        pattern[:evening] = dose
      when /three times a day|tds/
        pattern[:morning] = dose
        pattern[:afternoon] = dose
        pattern[:evening] = dose
      when /four times a day|qid/
        pattern.each_key { |k| pattern[k] = dose }
      end
    end

    result = "#{pattern[:morning]} - #{pattern[:afternoon]} - #{pattern[:evening]} - #{pattern[:night]}"
    result
  end

  def self.dash_formatter(id)
    return "" if id.blank?
    if id.length > 9
      return id[0..(id.length/3)] + "-" +id[1 +(id.length/3)..(id.length/3)*2]+ "-" +id[1 +2*(id.length/3)..id.length]
    else
      return id[0..(id.length/2)] + "-" +id[1 +(id.length/2)..id.length]
    end
  end

  def self.source_of_meds(patient_id,inventory_id)

    if inventory_id.match(/g/i)
      return "General"
    else
      pmap_med = PmapInventory.where("pap_identifier = ? AND voided = ?", inventory_id, false).pluck(:patient_id)

      if pmap_med.blank?
        return "General"
      else
        if pmap_med.include?(patient_id)
          return "PMAP"
        else
          return "Borrowed"
        end
      end
    end
  end


  def self.calculate_gn_thresholds

    sets = get_threshold_sets

    items = GeneralInventory.where("voided = ?", false).group(:drug_id).sum(:current_quantity)

    (items || []).each do |drug_id, count|
      (sets || []).each do |id,threshold|
        if threshold["items"].include? drug_id
          threshold["count"] += count
        end
      end
    end

    (sets || []).each do |id,set|
      set["items"] = []
    end
    return sets
  end

  def self.create_directions(dose, route, frequency, prn)
    I18n.locale = I18n.default_locale
    routes = {"oral"=>I18n.t('menu.terms.take'), "topical"=>I18n.t('menu.terms.apply'),
              "injection"=>I18n.t('menu.terms.inject'),"respiratory"=>I18n.t('menu.terms.inhale'),"other"=>""}

    frequencies = {"OD"=> I18n.t('forms.options.once_a_day'), "BD"=>I18n.t('forms.options.two_times_a_day'),
                   "TDS"=>I18n.t('forms.options.three_times_a_day'), "QID"=>I18n.t('forms.options.four_times_a_day'),
                   "QHR"=>I18n.t('forms.options.every_hour'), "Q4HRS"=>I18n.t('forms.options.every_four_hours'),
                   "EOD"=>I18n.t('forms.options.every_other_day'),"QN" =>I18n.t('forms.options.every_night'),
                   "Q2HRS"=>I18n.t('forms.options.every_two_hours'), "QWK"=>I18n.t('forms.options.once_a_week')}

    prn = (prn == "PRN" ? I18n.t('forms.options.as_needed') : '')

    return (routes[route.downcase] + " "+ dose.to_s + " " + frequencies[frequency] +" " + prn).titleize
  end

  def get_facility_name
    YAML.load_file("#{Rails.root}/config/application.yml")['facility_name']
  end

  def self.print_location(location_id)
    location = Location.find(location_id)

    # label width in dots
    label_width = 801
    label = ZebraPrinter::Label.new(label_width, 329, '026', false)

    label.font_size = 3
    label.font_horizontal_multiplier = 1
    label.font_vertical_multiplier = 1
    label.left_margin = 10

    label.draw_multi_text(location.name.to_s.strip, column_width: 500)
    draw_label_barcode(label, location.location_id, "Location No : #{location.location_id}")

    label.print(1)
  end

  def self.bottle_item(route, dose_form)
    forms = %w[Suspension Inhalant Spray Cream Foam Oil Solution Lotion Bar
    Gel Ointment Paste Powder]
    routes = %w[Oral Respiratory Topical]

    if forms.include?(dose_form.titleize) && routes.include?(route.titleize)
      return true
    else
      return false
    end
  end

  private

  def get_facility_phone
    YAML.load_file("#{Rails.root}/config/application.yml")['facility_phone_number']
  end

  def self.get_threshold_sets
    sets = DrugThresholdSet.where("voided = ? ", false).pluck(:threshold_id,:rxaui)

    mappings = {}
    sets.each do | element|
      if mappings[element[0]].blank?
        threshold = DrugThreshold.find(element[0])
        mappings[element[0]] = {"items" => [], "count" => 0,"name" => threshold.drug_name,"threshold" => threshold.threshold}
      end
      mappings[element[0]]["items"] << element[1]
    end
    return mappings
  end
end


