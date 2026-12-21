# frozen_string_literal: true

# typed: true

class UpdateAusp
  @queue = :ontheair

  def self.perform
    Asset.import_ausparks(true,false,true)
  end
end
