Rails.application.config.after_initialize do
  if Rails.cache.is_a?(SolidCache::Store)
    SolidCache::Record.connection_pool.with_connection do |conn|
      unless conn.table_exists?("solid_cache_entries")
        load Rails.root.join("db/cache_schema.rb")
      end
    end
  end
rescue StandardError => e
  Rails.logger.warn("SolidCache auto-setup skipped: #{e.message}")
end
