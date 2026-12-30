# frozen_string_literal: true

# typed: false

class DxccPrefix < ApplicationRecord
  belongs_to :continent, foreign_key: :continent_code, primary_key: :code, optional: true

  after_commit { self.class.clear_cache! }

  def self.prefix_lookup
    @prefix_lookup ||= includes(:continent).each_with_object({}) do |row, hash|
      next if row.prefix.blank?

      clean_prefix = row.prefix.upcase
      continent_name = row.continent&.name
      label = continent_name.present? ? "#{row.name} (#{continent_name})" : row.name

      hash[clean_prefix] = {
        record: row,
        label: label,
        continent_code: row.continent_code.to_s
      }
    end
  end

  # Call this in an after_save / after_destroy callback if an admin ever edits prefixes
  def self.clear_cache!
    @prefix_lookup = nil
    @max_prefix_length = nil
  end

  def self.lookup_entry(callsign)
    clean = callsign.to_s.upcase.gsub(/[^A-Z0-9\/]/, "")
    return nil if clean.empty?

    table = prefix_lookup
    @max_prefix_length ||= table.keys.map(&:length).max || 0

    # Walk down from longest possible prefix to 1 char (matches ORDER BY length(prefix) DESC LIMIT 1)
    max_len = [ clean.length, @max_prefix_length ].min
    max_len.downto(1) do |len|
      entry = table[clean[0, len]]
      return entry if entry
    end

    nil
  end

  def self.from_call(callsign)
    lookup_entry(callsign)&.fetch(:record)
  end

  def self.name_from_call(callsign)
    lookup_entry(callsign)&.fetch(:label) || "Unrecognised callsign prefix"
  end

  def self.continent_from_call(callsign)
    lookup_entry(callsign)&.fetch(:continent_code) || ""
  end

  def code_name
    self.name+" ("+self.prefix+")"
  end
  def self.get_assets_with_type(dxcc = "ZL", at_date = Time.now)
    sql = <<-SQL
          SELECT a.is_active AS is_active,#{' '}
            d.prefix AS name,#{' '}
            a.asset_type AS type,#{' '}
            COUNT(DISTINCT(a.code)) AS code_count,#{' '}
            ARRAY_agg(a.code) AS site_list#{' '}
          FROM dxcc_prefixes d#{' '}
          INNER JOIN assets a ON a.country=d.prefix#{' '}
          WHERE a.minor IS NOT true#{' '}
            AND (a.valid_from is null OR a.valid_from<=:at_date)#{' '}
            AND ((a.valid_to is null AND a.is_active=true) OR a.valid_to>=:at_date)#{' '}
            AND d.prefix=:dxcc#{' '}
          GROUP BY d.prefix, a.asset_type, a.is_active, a.minor;
    SQL
    sanitized_sql = sanitize_sql_array([ sql, { at_date: at_date, dxcc: dxcc } ])

    Asset.find_by_sql [ sanitized_sql ]
  end
end
