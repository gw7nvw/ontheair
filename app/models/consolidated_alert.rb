class ConsolidatedAlert < ApplicationRecord

  def before_save_actions
     add_location
     self.comments=self.comments[0..254] if self.comments
  end

  def add_location
    most_accurate = Asset.get_most_accurate_location(self.code)
    self.location = most_accurate[:location] if most_accurate
end

  def add_dxcc
    if !self.dxcc or !self.continent then
      reference = self.code.first if self.code
      if reference  then
        dxccs = DxccPrefix.find_by("'#{reference}' like concat(iso_code,'-%%') or '#{reference}' like concat('LL',iso_code,'-%%')")
        dxccs = DxccPrefix.find_by("'#{reference}' like concat(prefix,'FF-%%') or '#{reference}' like concat(prefix,'/%%') or '#{reference}' like concat(prefix,'_/%%')") if !dxccs

        # VK SIOTA
        dxccs = DxccPrefix.find_by(prefix: "VK") if !dxccs and reference.match(/^VK-.*/)
        # ILLW
        dxccs = DxccPrefix.find_by("'#{reference}' like concat(iso_code,'0%%')") if !dxccs
        if dxccs
          self.dxcc = dxccs.prefix
          self.continent = dxccs.continent_code
        end
      end

      # fall back on callsign analysis
      if !self.dxcc and !self.act_callsign.blank?
        dxcc = DxccPrefix.from_call(self.act_callsign)
        if dxcc
          self.dxcc = dxcc.prefix
          self.continent = dxcc.continent_code
        end
      end
    end
  end

end
