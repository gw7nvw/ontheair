class CreateParseFreqToKhzFunction < ActiveRecord::Migration[7.1]
  def up
    execute <<~SQL
      CREATE OR REPLACE FUNCTION parse_freq_to_khz(raw_freq TEXT)
      RETURNS NUMERIC AS $$
      DECLARE
          cleaned TEXT;
          band_match TEXT;
          freq_match TEXT[];
          num_val NUMERIC;
          unit_val TEXT;
      BEGIN
          IF raw_freq IS NULL OR trim(raw_freq) = '' THEN
              RETURN NULL;
          END IF;

          cleaned := lower(trim(raw_freq));

          -- 1. Explicit wavelength bands (e.g., '40m', '80-20m', '70cm', '1.2cm')
          band_match := substring(cleaned FROM '^([0-9]+(?:\.[0-9]+)?)\s*(?:-[0-9]+(?:\.[0-9]+)?\s*)?(m|cm|mm)\y');
          IF band_match IS NOT NULL THEN
              IF cleaned ~ '^[0-9]+(?:\.[0-9]+)?\s*(?:-[0-9]+(?:\.[0-9]+)?\s*)?mm\y' THEN
                  RETURN CASE band_match::NUMERIC
                      WHEN 6   THEN 47000000    -- 47 GHz
                      WHEN 4   THEN 76000000    -- 76 GHz
                      WHEN 2.5 THEN 122250000   -- 122 GHz
                      WHEN 2   THEN 134000000   -- 134 GHz
                      WHEN 1.2 THEN 241000000   -- 241 GHz
                      ELSE NULL
                  END;
              ELSIF cleaned ~ '^[0-9]+(?:\.[0-9]+)?\s*(?:-[0-9]+(?:\.[0-9]+)?\s*)?cm\y' THEN
                  RETURN CASE band_match::NUMERIC
                      WHEN 70  THEN 430000      -- 430 MHz
                      WHEN 33  THEN 902000      -- 902 MHz
                      WHEN 23  THEN 1296000     -- 1.296 GHz
                      WHEN 13  THEN 2320000     -- 2.32 GHz
                      WHEN 9   THEN 3400000     -- 3.4 GHz
                      WHEN 6   THEN 5760000     -- 5.76 GHz
                      WHEN 3   THEN 10368000    -- 10.368 GHz
                      WHEN 1.2 THEN 24048000    -- 24.048 GHz
                      ELSE NULL
                  END;
              ELSE
                  RETURN _meter_band_to_khz(band_match::NUMERIC);
              END IF;
          END IF;

          -- 2. First number + immediately attached unit (if any)
          freq_match := regexp_match(cleaned, '([0-9]+(?:\.[0-9]+)?|\.[0-9]+)\s*(ghz|mhz|khz|hz)?\y');
          IF freq_match IS NULL THEN
              RETURN NULL;
          END IF;

          num_val  := freq_match[1]::NUMERIC;
          unit_val := freq_match[2];

          IF num_val = 0 THEN
              RETURN NULL;
          END IF;

          -- 3. Convert based on explicit unit or smart heuristics
          IF unit_val = 'ghz' THEN
              RETURN num_val * 1000000;
          ELSIF unit_val = 'mhz' THEN
              RETURN num_val * 1000;
          ELSIF unit_val = 'khz' THEN
              RETURN num_val;
          ELSIF unit_val = 'hz' THEN
              RETURN num_val / 1000;
          ELSE
              -- Bare integers matching standard meter bands (excluding 10 so bare '10' -> 10 MHz for ZL/VK)
              IF freq_match[1] !~ '\.' AND num_val IN (2200, 630, 160, 80, 60, 40, 30, 20, 17, 15, 12, 6, 4, 2) THEN
                  RETURN _meter_band_to_khz(num_val);
              ELSIF num_val < 130 THEN
                  RETURN num_val * 1000;
              ELSIF num_val >= 100000000 THEN
                  RETURN num_val / 1000;
              ELSE
                  RETURN num_val;
              END IF;
          END IF;
      END;
      $$ LANGUAGE plpgsql IMMUTABLE;

      CREATE OR REPLACE FUNCTION _meter_band_to_khz(band NUMERIC)
      RETURNS NUMERIC AS $$
      BEGIN
          RETURN CASE band
              WHEN 2200 THEN 136        -- LF
              WHEN 630  THEN 472        -- MF
              WHEN 160  THEN 1800
              WHEN 80   THEN 3500
              WHEN 60   THEN 5350
              WHEN 40   THEN 7000
              WHEN 30   THEN 10100
              WHEN 20   THEN 14000
              WHEN 17   THEN 18068
              WHEN 15   THEN 21000
              WHEN 12   THEN 24890
              WHEN 10   THEN 28000
              WHEN 8    THEN 40000
              WHEN 6    THEN 50000
              WHEN 5    THEN 60000
              WHEN 4    THEN 70000
              WHEN 2    THEN 144000
              WHEN 1.25 THEN 222000
              ELSE NULL
          END;
      END;
      $$ LANGUAGE plpgsql IMMUTABLE;
    SQL
  end

  def down
    execute <<~SQL
      DROP FUNCTION IF EXISTS parse_freq_to_khz(TEXT);
      DROP FUNCTION IF EXISTS _meter_band_to_khz(NUMERIC);
    SQL
  end
end

