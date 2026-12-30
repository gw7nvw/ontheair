# frozen_string_literal: true

# typed: strict

class AssetType < ActiveRecord::Base

  after_commit { self.class.clear_cache! }

  def self.cached_by_name(name)
    return nil if name.blank?

    @by_name ||= all.index_by(&:name)
    @by_name[name]
  end

  def self.clear_cache!
    @by_name = nil
  end

  def self.all_allow_multi?(pnp_classes)
    return true if pnp_classes.blank?
    sql = <<-SQL
       SELECT NOT EXISTS (
        select 1 from#{' '}
        unnest(ARRAY[:pnp_classes]) AS c1(pnp_class)
        -- 2. Look for combinations that are MISSING from the asset_types table
        LEFT JOIN asset_types at
          ON (at.pnp_class = c1.pnp_class AND at.allow_multi=true)
        WHERE at.pnp_class IS NULL  -- Filters for missing records
      ) as result;
    SQL
    # 2. Bind the variables safely (Double-check that start_time and zone are not nil)
    sanitized_sql = sanitize_sql_array([ sql, { pnp_classes: pnp_classes } ])
  
    # 3. Pull raw string text directly from the execution block
    result = connection.select_all(sanitized_sql)
  
    result.first["result"]
  end
end
