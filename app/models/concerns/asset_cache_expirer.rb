module AssetCacheExpirer
  extend ActiveSupport::Concern

  included do
    after_commit :expire_asset_activity_caches
  end

  private

  def expire_asset_activity_caches
    codes = []
    codes.concat(Array(asset_codes))  if respond_to?(:asset_codes)
    codes.concat(Array(asset1_codes)) if respond_to?(:asset1_codes)
    codes.concat(Array(asset2_codes)) if respond_to?(:asset2_codes)
    codes << summit_code              if respond_to?(:summit_code)

    controller = ActionController::Base.new
    codes.compact.uniq.each do |code|
      controller.expire_fragment([ "asset_activity_v1", code ])
    end
  end
end
