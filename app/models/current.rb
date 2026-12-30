class Current < ActiveSupport::CurrentAttributes
  attribute :users_by_callsign, :dxcc_by_callsign

  def users_by_callsign
    attributes[:users_by_callsign] ||= {}
  end

  def dxcc_by_callsign
    attributes[:dxcc_by_callsign] ||= {}
  end

  def assets_by_code
    attributes[:assets_by_code] ||= {}
  end

end
