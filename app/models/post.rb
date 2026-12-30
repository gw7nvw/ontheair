# frozen_string_literal: true

# typed: false

class Post < ActiveRecord::Base
  include PostsHelper
  include MapHelper
  MAX_SPOT_CONSOLIDATION_TIME = 15

  has_attached_file :image,
                    path: ":rails_root/public/system/:attachment/:id/:basename_:style.:extension",
                    url: "/system/:attachment/:id/:basename_:style.:extension"

  do_not_validate_attachment_file_type :image
  belongs_to :creator, class_name: "User", foreign_key: :created_by_id, optional: true
  belongs_to :updator, class_name: "User", foreign_key: :updated_by_id, optional: true
  
  
  with_options on: :user_submission do
    validate :freq_is_valid
  end

  before_save { before_save_actions }
  after_save { after_save_actions }
  attr_accessor :temp_item_id

  def freq_is_valid
    if self.freq and self.freq.to_f>0 
      band = Band.find_by('? >= min_frequency and ?<= max_frequency', self.freq.to_f, self.freq.to_f)
      if !band
        errors.add(:freq, "The frequency #{self.freq} MHz does not lie in a recognised amater band")
      end
    end
  end

  def after_save_actions
    update_item
  end

  def before_save_actions
    check_codes
    self.mode = self.mode.upcase if self.mode
    #store callsign before stripping
    self.raw_callsign=callsign if self.raw_callsign.blank? 
    self.callsign=User.remove_call_suffix(callsign.upcase) if callsign
    location=get_most_accurate_location
    add_containing_codes
    # again to vet child codes added
    check_codes
    assign_operating_conditions
    update_site
    self.site = self.site[0..254] if self.site
  end

  def assign_operating_conditions
    if self.callsign
      self.is_portable = true if self.callsign.upcase.match(/\/P$/)
      self.is_qrp = true if self.callsign.upcase.match(/\/QRP$/)
      self.is_mobile = true if self.callsign.upcase.match(/\/M$/)
    end
  end

  def update_site
    sites = []
    self.asset_codes.each do |ac|
      assets = Asset.assets_from_code(ac)
      maidenhead = (assets && (assets.count > 0) && assets.first[:asset] ? " {#{assets.first[:asset].maidenhead}}" : "")
      if (assets && (assets.count > 0)) 
          sites += [ "#{(assets.first[:name] || '')} [#{ac}]#{maidenhead}" ]
      else
        sites += ["#{ac}"]
      end
    end
    self.site = sites.join("; ") if !sites.blank?
  end

  def update_item
    i = item
    if i
      i.touch
      i.save
    end
  end

  attr_accessor :x1
  attr_accessor :y1
  attr_accessor :location1
  require "htmlentities"

  def created_by_name
    @created_by_name ||= creator&.callsign || "Unknown" # keep your existing fallback
  end

  def updated_by_name
    @updated_by_name ||= updator&.callsign || "Unknown" # keep your existing fallback
  end

  def assets
    asset_codes ? Asset.where(code: asset_codes) : []
  end

  def asset_names
    asset_names = assets.map(&:name)
    asset_names ||= ""
    asset_names
  end

  def asset_code_names
    if asset_codes
      asset_names = asset_codes.map do |ac|
        asset = Asset.assets_from_code(ac).first
        asset ? "[" + asset[:code] + "] " + asset[:name] : ""
      end
    end
    asset_names ||= []
    asset_names
  end

  def add_map_image
    map_image = MapImageService.generate_matrix(self.asset_codes, "raw")

    # 2. Wrap the binary string in an in-memory IO stream buffer
    image_io = StringIO.new(map_image)

    # 3. Add an on-the-fly virtual filename attribute so Paperclip can deduce the content type
    # (e.g., matching the extension to determine image/jpeg processing rules)
    image_io.define_singleton_method(:original_filename) { "map_matrix_#{Time.now.to_i}.jpg" }
    image_io.define_singleton_method(:content_type) { "image/jpeg" }
    self.image = image_io
    self.image_file_name_will_change!
    self.image_updated_at_will_change!
    self.save
  end

  def images
    id ? Image.where(post_id: id) : []
  end

  def files
    #  if self.id then ufs=Uploadedfile.where(post_id: self.id) else [] end
    []
  end

  def is_file
    #    if self.image_content_type and self.image_content_type[0..10]=='application' then true else false end
    false
  end

  def is_image
    image_content_type && (image_content_type[0..4] == "image") ? true : false
  end

  def topic_name
    topic = Topic.find_by_id(topic_id)
    topic ? topic.name : ""
  end

  def topic
    @parent_topic = Topic.find_by_id(topic_id)
  end

  def topic_id
    topic = nil
    item = self.item
    topic = item.topic_id if item
    topic
  end

  def item
    item = nil
    items = Item.find_by_sql [ "select * from items where item_type='post' and item_id=" + id.to_s ] if id
    item = items.first if items
    item
  end

  def check_codes
    newcodes = []
    asset = nil
    asset_codes.each do |code|
      a = Asset.assets_from_code(code)
      a = a.first
      asset = a[:asset] if a && a[:asset]
      if is_qrp then
        if !a && !(description || "").include?(code)
          self.description = [description,  code].compact.join('; ')
          code = nil
        end
      else
        if !a && !(description || "").include?("Unknown location: " + code)
          self.description = [description,  "Unknown location: " + code].compact.join('; ')
          code = nil
        end
      end
      newcodes += [ code ] if code
    end

    self.asset_codes = Asset.find_master_codes(newcodes.uniq) if !newcodes.blank?
  end

  def add_containing_codes
    if !do_not_lookup == true
      self.asset_codes = get_all_asset_codes if asset_codes
    end
  end

  def get_all_asset_codes
    codes = asset_codes.uniq
    initial_classes = Asset.get_pnp_classes_from_codes(asset_codes)
    newcodes = codes
    if loc_source=="user" then
      newcodes = Asset.containing_codes_from_location(location, nil, true)
    else
      codes.each do |code|
        newcodes += Asset.containing_codes_from_parent(code)
      end
    end
    newcodes = newcodes.uniq
    # filter out POTA / WWFF if user does not use those schemes
    user = User.find_by(callsign: callsign.upcase) if callsign
    if user && (user.logs_pota == false) then newcodes = newcodes.reject { |code| Asset.get_asset_type_from_code(code) == "pota park" } end
    if user && (user.logs_wwff == false) then newcodes = newcodes.reject { |code| Asset.get_asset_type_from_code(code) == "wwff park" } end
    if user && (user.logs_ausparks == false) then newcodes = newcodes.reject { |code| Asset.get_asset_type_from_code(code) == "ausparks park" } end

    # check we heven't deleted the original spotted codes
    newcodes = (newcodes + asset_codes).uniq

    # check we haven't added illegal nfers
    added_codes = newcodes - asset_codes
    added_classes = Asset.get_pnp_classes_from_codes(added_codes)
    nfer_classes = added_classes & initial_classes
    nfer_classes.each do |nfer|
      at=AssetType.find_by(pnp_class: nfer)
      if at
        if !at.allow_multi==true
          puts "REJECT: #{nfer}"
          newcodes = newcodes.reject { |code| Asset.get_asset_type_from_code(code) == at.name }
          newcodes = (asset_codes + newcodes).uniq
        end
      end
    end

    newcodes
  end

  def send_to_all(debug = false)
    from = User.find_by(id: self.updated_by_id)
    return if !from
    idate = self.referenced_date.strftime("%Y-%m-%d")
    itime = self.referenced_time.strftime("%H:%M") 
    tzname = "UTC"
    topic = Topic.find_by(id: topic_id)
    assets = self.asset_codes

    if ENV["RAILS_ENV"] != "production"
        Resque.logger.info "API: not sending in #{ENV['RAILS_ENV']} environment - #{[ debug, from, callsign, assets, freq, mode, description, topic, idate, itime, tzname ]}"
    else
      result = true
      messages = ""
      return { result: success, messages: "" } if do_not_publish == true

      if topic && topic.is_spot
        # SPOT
        assets.each do |ac|
          asset_type = Asset.get_asset_type_from_code(ac)
          puts "DEBUG :" + asset_type + ":"
          matched = false
          if (asset_type == "pota park") || (asset_type == "POTA")
            puts "DEBUG: send " + ac + " to POTA"
            pota_response = send_to_pota(debug, from.callsign, callsign, ac, freq, mode, description)
            result = (result && pota_response[:result])
            messages += pota_response[:messages]
            matched = true
          elsif (asset_type == "WWFF") || (asset_type == "wwff park")
            puts "DEBUG: send " + ac + " to WWFF"
            wwff_response = send_to_wwff(debug, from.callsign, callsign, ac, freq, mode, description)
            # for now, send WWFF to PnP as well
            result = (result && wwff_response[:result])
            messages += wwff_response[:messages]
            matched = false
          elsif (asset_type == "SOTA") || (asset_type == "summit")
            puts "DEBUG: send " + ac + " to SOTA"
            sota_response = send_to_sota(debug, from.acctnumber, callsign, ac, freq, mode, description)
            result = (result && sota_response[:result])
            messages += sota_response[:messages]
            matched = true
          elsif (asset_type == "HEMA") || (asset_type == "hump")
            puts "DEBUG: send " + ac + " to HEMA"
            hema_response = Post.send_to_hema(debug, from.acctnumber, callsign, ac, freq, mode, description)
            result = (result && hema_response[:result])
            messages += hema_response[:messages]
          elsif asset_type == "llota lake"
            puts "DEBUG: send " + ac + " to LLOTA"
            llota_response = Post.send_to_llota(debug, from.callsign, callsign, ac, freq, mode, description)
            result = (result && llota_response[:result])
            messages += llota_response[:messages]
            matched = true
          end
          next unless (result == false) || (matched == false)
          #          puts "DEBUG: send " + ac + " to PnP"
          #          pnp_response = Post.send_to_pnp(debug, ac, callsign, freq, mode, description, topic, idate, itime, tzname, self.updated_by_name)
          #          result = (result && pnp_response[:result])
          #          messages += pnp_response[:messages]
        end
      else
        #        # ALERT so only send to PNP
        #        assets.each do |ac|
        #          pnp_response = Post.send_to_pnp(debug, ac, callsign, freq, mode, description, topic, idate, itime, tzname, self.updated_by_name)
        #          result = (result && pnp_response[:result])
        #          messages += pnp_response[:messages]
        #        end
      end
    end
    { result: result, messages: messages }
  end

  def send_to_wwff(debug, from, callsign, a_code, freq, mode, description)
    result = true
    messages = ""

    # is this a valid WWFF reference?
    asset_type = Asset.get_asset_type_from_code(a_code)
    asset = Asset.find_by(code: a_code)
    lat=""
    long=""
    if asset then
      long=asset.location.x
      lat=asset.location.y
    end

    if (asset_type == "wwff park") || (asset_type == "WWFF")

      if debug then
        url = URI.parse("https://spots-dev.cuf.fi/api/spots/add")
      else
        url = URI.parse("https://spots.wwff.co/api/spots/add")
      end

      http = Net::HTTP.new(url.host, url.port)
      http.use_ssl = true
      http.verify_mode = OpenSSL::SSL::VERIFY_NONE

      req = Net::HTTP::Post.new("#{url.path}?", "Content-Type" => "application/json", "connection" => "keep-alive", "X-API-Key" => "#{Rails.application.credentials.wwff_api_key}", "User-Agent" => "ontheair.nz")

      payloadspot = {
        'activator': callsign.upcase,
        'spotter': from.upcase,
        'frequency_khz': (freq.to_f * 1000).to_s,
        'reference': a_code.upcase,
        'mode': mode.upcase,
        'remarks': (description || "") + " (ontheair)",
        'latitude': lat.to_s,
        'longitude': long.to_s
      }

        #        if debug then
        puts "Sending SPOT to WWFF"
        #        end

        req.body = payloadspot.to_json
        begin
          res = http.request(req)
          puts "DEBUG: WWFF response"
          wspots = JSON.parse(res.body)

        rescue StandardError
          puts "Send to WWFF failed"
          result = false
          messages = "Failed to contact WWFF server"
        else
          success = wspots["success"]
          errormsg = wspots["error"]
          if !success
            if wspots["message"] then messages = "WWFF "+wspots["message"] end
            result = false
          end
          if errormsg
            messages = "WWFF "+errormsg
            if wspots["errors"] then messages += "("+wspots["errors"].to_s+")" end
            result = false
          end
          if result==true
           messages = "Sent spot to WWFF; "
          end
        end
    else
        messages = "Invalid WWFF code: " + a_code + "; "
        result = false
    end
    { result: result, messages: messages }
  end

  def send_to_pota(debug, from, callsign, a_code, freq, mode, description)
    result = true
    messages = ""
    if debug then
      return { result: result, messages: messages }
    end

    # is this a valid sota reference?
    asset_type = Asset.get_asset_type_from_code(a_code)

    if (asset_type == "pota park") || (asset_type == "POTA")

      url = URI.parse("https://api.pota.app/spot")

      a_code = "K-TEST" if debug

      http = Net::HTTP.new(url.host, url.port)
      http.use_ssl = true
      http.verify_mode = OpenSSL::SSL::VERIFY_NONE

      parts = a_code.split("-")
      if parts.count == 2
        region = parts[0]
        subcode = parts[1]

        payloadspot = {
          'activator': callsign.upcase,
          'spotter': from.upcase,
          'frequency': (freq.to_f * 1000).to_s,
          'reference': region.upcase + "-" + subcode,
          'mode': mode.upcase,
          'source': "Web",
          'comments': description
        }

        #        if debug then
        puts "Sending SPOT to POTA"
        #        end

        #        req = Net::HTTP::Get.new("#{url.path}?".concat(payloadspot.collect { |k,v| "#{k}=#{CGI::escape(v.to_s)}" }.join('&')), 'Content-Type' => 'application/json' )
        if !debug
          req = Net::HTTP::Post.new("#{url.path}?", "Content-Type" => "application/json", "User-Agent" => "ontheair.nz")
          req.body = payloadspot.to_json
          begin
            res = http.request(req)
            puts "DEBUG: POTA response"
            puts res.body.encode("UTF-8", invalid: :replace, undef: :replace, replace: "?")
            pspots = JSON.parse(res.body)
          rescue StandardError
            puts "Send to POTA failed"
            result = false
            messages = "Failed to contact POTA server"
          else
            ourspot = pspots.find { |ps| (ps["activator"] == callsign.upcase) && (ps["reference"] == region.upcase + "-" + subcode) && (ps["mode"] == mode.upcase) && ((ps["frequency"]).to_i == (freq.to_f * 1000).to_i) }
            if !ourspot
              result = false
              puts "DUBUG: spot not accepted by POTA"
              messages = "Spot not accepted by POTA for: " + a_code + "; "
            else
              messages = "Sent spot to POTA; "
            end
          end
        end
      else
        puts "Invalid POTA code: " + a_code
        messages = "Invalid POTA code: " + a_code + "; "
        result = false
      end
    elsif debug
      puts "Not a POTA asset: " + a_code
      messages = "Not a POTA asset: " + a_code + "; "
      result = false
    end
    { result: result, messages: messages }
  end

  def self.send_to_llota(debug, from, callsign, a_code, freq, mode, description)
    result = false
    messages = ""
    url = URI.parse("https://llota.app/api/public/spots/spot")
    http = Net::HTTP.new(url.host, url.port)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_NONE

    asset = Asset.find_by(code: a_code)
    asset_type = Asset.get_asset_type_from_code(a_code)
    if asset && (asset_type == "llota lake")
      payloadspot = {
        'callsign': callsign.upcase,
        'frequency': (freq.to_f).to_s,
        'reference': a_code,
        'mode': mode.upcase,
        'source': "ontheair",
        'comments': description,
        'spotter_eallsign': from.upcase
      }

      #        if debug then
      puts "Sending SPOT to LLOTA"
      #        end

      if !debug
        req = Net::HTTP::Post.new("#{url.path}?", "Content-Type" => "application/json", "User-Agent" => "ontheair.nz", "X-API-Key" => Rails.application.credentials.llota_api_key)
        req.body = payloadspot.to_json
        begin
          res = http.request(req)
          puts "DEBUG: LLOTA response"
          puts res.body.encode("UTF-8", invalid: :replace, undef: :replace, replace: "?")
          response = JSON.parse(res.body)
        rescue StandardError
          puts "Send to LLOTA failed"
          result = false
          messages = "Failed to contact LLOTA server"
        else
          Rails.logger.info "LLOTA Response: #{response.to_json}"
          if response["spot_id"] and response["spot_id"].to_i > 0 then
            messages = "Sent spot to LLOTA; "
            result = true
          else
            result = false
            messages = "Spot not accepted by LLOTA server"
          end
        end
      end
    end
    { result: result, messages: messages }
  end

  def self.send_to_hema(_debug, _from, callsign, a_code, freq, mode, _description)
    result = false
    messages = ""
    asset = Asset.find_by(code: a_code)
    asset_type = Asset.get_asset_type_from_code(a_code)
    if asset && ((asset_type == "hump") || (asset_type == "HEMA"))
      modes = { "AM" => 1, "FM" => 2, "CW" => 3, "SSB" => 4, "USB" => 4, "LSB" => 4, "DATA" => 7, "OTHER" => 9 }
      mode = mode.upcase
      modekey = modes[mode]
      modekey ||= 7
      puts modekey, mode

      params = "?number=" + asset.old_code + "&frequency=" + freq.to_s + "&callsign=" + callsign + "&modeKey=" + modekey.to_s + "&seededPair=2C1CD544EC774B90884839AC4DECEB9F2E2638EABBFF4CEB8B4085AE1CD26283"

      puts "sending spot to HEMA"
      uri = URI("http://www.hema.org.uk/submitMobileSpot.jsp")
      puts "DEBUG: http://www.hema.org.uk/submitMobileSpot.jsp" + params
      http = Net::HTTP.new(uri.host, uri.port)
      req = Net::HTTP::Get.new(uri.path + params, "User-Agent" => "ontheair.nz")
      begin
        response = http.request(req)
        result = true if response
      rescue StandardError
        messages = "Failed to contact HEMA server"
      else
        messages = "Sent spot to HEMA; "
      end
    end
    { result: result, messages: messages }
  end

  def send_to_sota(debug, from, callsign, a_code, freq, mode, description)
    result = true
    messages = ""

    # is this a valid sota reference?
    asset_type = Asset.get_asset_type_from_code(a_code)
    puts ":" + asset_type + ":"
    if (asset_type == "SOTA") || (asset_type == "summit")
      begin
        jscreds = Keycloak::Client.get_token(Rails.application.credentials.sota_user,
                                             Rails.application.credentials.sota_password,
                                             Rails.application.credentials.sota_client_id,
                                             Rails.application.credentials.sota_secret)
        creds = JSON.parse(jscreds)
        access_token = creds["access_token"]
        id_token = creds["id_token"]
        refresh_token = creds["refresh_token"] 

        if debug
          puts "DEBUG"
          url = URI.parse("https://cluster.sota.org.uk:8150/testme")
        else
          puts "LIVE"
          url = URI.parse("https://cluster.sota.org.uk:8150/spotme")
        end

        http = Net::HTTP.new(url.host, url.port)
        http.use_ssl = true
        http.verify_mode = OpenSSL::SSL::VERIFY_NONE

        parts = a_code.split("/")
        if parts.count == 2
          region = parts[0]
          subcode = parts[1]

          # workaround - add .0 to integer frequencies
          if freq and !freq.blank? and !freq.include?(".") then freq=freq.to_i.to_s+".0" end
          payloadspot = {
            'To': "+64273105319",
            'MessageTime': Time.now.utc.strftime("%a %b %d %H:%M:%S %Y"),
            'From': from,
            'MessageSid': "SMS_ZL",
            'Body': callsign + " " + region + " " + subcode + " " + freq + " " + mode + " " + description
          }

          if debug
            puts "Sending SPOT to SOTA"
          end

          req = Net::HTTP::Get.new("#{url.path}?"+(payloadspot.collect { |k, v| "#{k}=#{CGI.escape(v.to_s)}" }.join("&")), "Content-Type" => "application/json", "Authorization" => "bearer " + access_token, "id_token" => id_token, "connection" => "keep-alive", "User-Agent" => "ontheair.nz")
          begin
            res = http.request(req)
          rescue StandardError => e
            puts "Send to SOTA failed"
            result = false
            messages = "Failed to contact SOTA server"
            PushoverService.send_admin_alert("Send spot to SOTA failed with: #{e.message}. Notify Andy MM0LLD if this persists.")
          else
            if res.code!="200" then
              res_h = JSON.parse(res.body)
              messages = "Sending spot to SOTA failed. Error: #{res_h['error']}, Description: #{res_h['error-description']} (#{res.code})"
              u = User.find_by(acctnumber: from)
              if u
                message_html = "Ontheair failed to forward your spot to SOTAWatch.  This is usually because of invalid parameter values in the spot, or because your registered phone number at ontheair does not match your registered phone number at SOTAWatch.<br/>
                Your phone number at ontheair: #{from}<br/>
                Spot sent: #{callsign + " " + region + " " + subcode + " " + freq + " " + mode + " " + description}<br/>
                Error received from SOTAWatch: Error: #{res_h['error']}, Description: #{res_h['error-description']} (#{res.code})<br/>
                <br/>
                If this issue continues, please either<br/>
                - Correct your phone number at ontheair.nz<br/>
                - Correct your phone number at SOTAWatch (email andy.gm4lld@gmail.com to change your SMS number)<br/>
                - Disable SOTA SMS forwarding in your profile at ontheair.nz<br/>
                - or Email me back for assistance"
                SpotMailer.alert(
                  u.email,
                  "SOTA Spotting error (ontheair)",
                  message_html,
                  message_html.gsub("<br/>","\n"),
                  nil
                ).deliver_now
              end
              result = false
            else
              messages = "Sent spot to SOTA; "
            end
            puts "DEBUG: SOTA response"
            puts res.to_json
          end
        else
          puts "Invalid SOTA code: " + a_code
          messages = "Invalid SOTA code: " + a_code + "; "
          result = false
        end
      ensure
        if refresh_token
          begin
            # Hand-roll logout as keycloak logouts have been failing silently
            logout_url = "https://sso.sota.org.uk/auth/realms/SOTA/protocol/openid-connect/logout"
            uri = URI.parse(logout_url)
            http = Net::HTTP.new(uri.host, uri.port)
            http.use_ssl = (uri.scheme == 'https')

            client_id     = Rails.application.credentials.sota_client_id
            client_secret = Rails.application.credentials.sota_secret
            encoded_creds = Base64.strict_encode64("#{client_id}:#{client_secret}")

            request = Net::HTTP::Post.new(uri.path)
            request["Authorization"] = "Basic #{encoded_creds}"
            request["Content-Type"]  = "application/x-www-form-urlencoded"

            request.set_form_data({ "refresh_token" => refresh_token })

            response = http.request(request)

            # Keycloak returns a 204 No Content response on a successful back-channel logout
            if response.code == "204" or response.code == "200"
              Rails.logger.debug "SSO session successfully terminated."
            else
              Rails.logger.error("Keycloak rejected the logout request: #{response.code} - #{response.body}")
              PushoverService.send_admin_alert("Send logout to SOTA failed with: #{response.code} - #{response.body}. SSO session will be left open (bad)")
            end
          rescue => e
            Rails.logger.error("Failed to execute native HTTP logout: #{e.message}")
            PushoverService.send_admin_alert("Send logout to SOTA failed with: #{e.message}. SSO session will be left open (bad).")
          end
        end
      end
    elsif debug
      puts "Not a SOTA asset: " + a_code
      messages = "Not a SOTA asset: " + a_code + "; "
      result = false
    end
    { result: result, messages: messages, response: res }
  end

  def Post.send_to_pnp(debug, ac, callsign, freq, mode, description, topic, idate, itime, tzname, updated_by_name)
    return { result: true, messages: "" }

    description = (description || "")+" (de #{updated_by_name})"
    result = false
    messages = ""
    dbtext = debug ? "/DEBUG" : ""
    puts "DEBUG status: " + dbtext
    if topic && topic.is_alert
      dayflag = itime && !itime.empty? ? false : true
      dt = (idate || "") + " " + (itime || "")
      if dt && (dt.length > 1)
        if dayflag
          tt = dt.in_time_zone("UTC")
        elsif tzname == "UTC"
          tt = dt.in_time_zone("UTC")
        else
          tt = dt.in_time_zone("Pacific/Auckland")
          tt = tt.in_time_zone("UTC")
        end
      end

      puts "sending alert(s) to PnP"

      code = ac.split("]")[0]
      code = code.delete("[")
      pnp_class = Asset.get_pnp_class_from_code(code)
      if pnp_class && (pnp_class != "")
        puts "sending alert to PnP"
        #        params = { "actClass" => pnp_class, "actCallsign" => callsign, "actSite" => code, "actMode" => mode.strip, "actFreq" => freq.strip, "actComments" => PostsHelper.convert_to_text(description.to_s), "userID" => "ZLOTA", "APIKey" => "4DDA205E08D2", "alDate" => tt ? tt.strftime("%Y-%m-%d") : "", "alTime" => tt ? tt.strftime("%H:%M") : "", "optDay" => dayflag ? "1" : "0" }
        #        uri = URI("http://parksnpeaks.org/api/ALERT" + dbtext)
        #        http = Net::HTTP.new(uri.host, uri.port)
        #        req = Net::HTTP::Post.new(uri.path, "Content-Type" => "application/json", "User-Agent" => "ontheair.nz")
        #        req.body = params.to_json
        #        begin
        #          response = http.request(req)
        #        rescue StandardError
        #          messages = "Failed to contact PnP server"
        #        else
        #          messages = "Sent to PnP; "
        #        end
      end
    end
    if topic.is_spot
      code = ac.split("]")[0]
      code = code.delete("[")
      pnp_class = Asset.get_pnp_class_from_code(code)
      if pnp_class && (pnp_class != "")
        #        params = { "actClass" => pnp_class, "actCallsign" => (callsign || updated_by_name), "actSite" => code, "mode" => mode.strip, "freq" => freq.strip, "comments" => PostsHelper.convert_to_text(description.to_s), "userID" => "ZLOTA", "APIKey" => "4DDA205E08D2" }
        #        puts "sending spot to PnP"
        #        uri = URI("http://parksnpeaks.org/api/SPOT" + dbtext)
        #        puts "DEBUG: http://parksnpeaks.org/api/SPOT" + dbtext
        #        http = Net::HTTP.new(uri.host, uri.port)
        #        req = Net::HTTP::Post.new(uri.path, "Content-Type" => "application/json", "User-Agent" => "ontheair.nz")
        #        req.body = params.to_json
        #        begin
        #          response = http.request(req)
        #        rescue StandardError
        #          messages = "Failed to contact PnP server"
        #        else
        #          messages = "Sent to PnP; "
        #        end
      end
    end
    if response && (response != "")
      result = true
      debugstart = response.body.index("received")
      debugfail = response.body.index("Failure")
      if debugfail
        puts "DEBUG: Send to PnP recieved failed"
        result = false
      end
      if debugstart
        messages = "PnP responsed with: " + response.body[debugstart..-1]
      end
    else
      if !messages || (messages == "") then messages = "Failed to send " + ac + " to PnP. Did you specify a valid place, frequency, mode & callsign?; " end
      result = false
    end

    { result: result, messages: messages }
  end

  def get_most_accurate_location
    if loc_source!="user"
      location = nil
      loc = Asset.get_most_accurate_location(asset_codes)
      location = loc[:location] if loc
      location
    else
      location = self.location
    end
  end
end
