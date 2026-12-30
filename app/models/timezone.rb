# frozen_string_literal: true

# typed: strict

class Timezone < ActiveRecord::Base

  after_commit { self.class.clear_cache! }

  def self.cached_by_id(id)
    return nil if id.blank?

    @by_id ||= all.index_by(&:id)
    @by_id[id.to_i]
  end

  def self.cached_by_name(name)
    return nil if name.blank?

    @by_name ||= all.index_by(&:name)
    @by_name[name]
  end

  def self.for_user(user)
    (cached_by_id(user.timezone) if user&.timezone.present?) || cached_by_name("UTC")
  end

  def self.clear_cache!
    @by_id = nil
    @by_name = nil
  end
end
