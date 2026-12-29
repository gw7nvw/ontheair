# frozen_string_literal: true

require "base64"

# typed: false
class Item < ActiveRecord::Base
  MAX_SPOT_CONSOLIDATION_TIME = 15
  MAX_SPOT_LIFETIME = 60
  SPOT_TOPIC = 35
  after_save :after_save_actions

  def after_save_actions
    update_topic_timestamp
    create_consolidated_spot if self.post and self.topic_id==SPOT_TOPIC
    create_consolidated_alert if self.post and self.topic_id==ALERT_TOPIC
  end

  def update_topic_timestamp
    if topic_id
      t = topic
      t.last_updated = Time.now
      t.save
    end
  end

  def comments
    comments = self.end_item.description if self.end_item
    comments
  end

  def raw_image
    if self.end_item.image_content_type
      image = File.read(self.end_item.image.path)
      image = Base64.encode64(image) if image
    end
    image
  end

  def summary
      callsign = self.end_item.callsign && !self.end_item.callsign.empty? ? self.end_item.callsign.upcase : self.end_item.updated_by_name
      if self.topic.is_spot
        if self.end_item.site then
          sites = self.end_item.site.split("; ")
        else
          sites = []
        end
        summary = callsign + " spotted on " + (((self.end_item.freq && !self.end_item.freq.empty?) || (self.end_item.mode && !self.end_item.mode.empty?)) ? (self.end_item.freq||"UNKNOWN") + " - " + self.end_item.mode : "UNKNOWN") + " at " + (sites && sites.count.positive? ? sites.first + (if sites && (sites.count > 1) then " et al." else "" end) : "UNKNOWN")

      elsif self.topic.is_alert
        if self.end_item.site then
          sites = self.end_item.site.split("; ")
        else
          sites = []
        end
        summary = callsign + " alerted for " + (self.end_item.referenced_date ? self.end_item.referenced_date.strftime("%Y-%m-%d") : "") + " " + (self.end_item.referenced_time ? self.end_item.referenced_time.strftime("%H:%M (UTC)") : "") + " at " + (sites && sites.count.positive? ? sites.first + (if sites && (sites.count > 1) then " et al." else "" end) : "UNKNOWN")
      else
        summary = "ontheair.nz: New post from " + self.end_item.updated_by_name + " in " + self.topic.name
      end
  end

  def url
    "https://ontheair.nz/topics/#{self.topic_id}#post#{self.id}"
  end

  def subtopic
    topic = (Topic.find_by_id(item_id) if item_type == "topic")
    topic
  end

  def file
    file = (Uploadedfile.find_by_id(item_id) if item_type == "file")
    file
  end

  def image
    image = (Image.find_by_id(item_id) if item_type == "image")
    image
  end

  def post
    post = (Post.find_by_id(item_id) if item_type == "post")
    post
  end

  def topic
    Topic.find_by_id(topic_id)
  end

  def end_item_path
    "/topics/" + topic_id.to_s if topic_id
  end

  def end_item
    enditem = nil
    if item_type == "file"
      enditem = Uploadedfile.find_by_id(item_id)
    elsif item_type == "image"
      enditem = Image.find_by_id(item_id)
    elsif item_type == "post"
      enditem = Post.find_by_id(item_id)
    elsif item_type == "topic"
      enditem = Topic.find_by_id(item_id)
    end
    enditem
  end
  def create_consolidated_alert
    ca = ConsolidatedAlert.find_by(post_id: id)
    ca = ConsolidatedAlert.new if !ca
    post = self.post
    ca.act_callsign = post.callsign
    ca.act_time = post.referenced_time
    ca.frequency = post.freq
    ca.mode = post.mode
    ca.comments = post.description
    ca.duration = post.duration
    aa = Asset.assets_from_code(post.asset_codes.join(','))
    ca.code = post.asset_codes
    ca.name = aa.map{|a| a[:name]}
    ca.act_type = aa.map{|a| a[:pnp_class]}
    ca.post_id = self.id
    ca.add_dxcc
    ca.save
  end

  def create_consolidated_spot
    round_freq = (post.freq||"0").to_d.round(3).to_s

    dups=ConsolidatedSpot.find_by_sql [ "select * from consolidated_spots where (updated_at > '#{MAX_SPOT_CONSOLIDATION_TIME.minutes.ago}' or ('#{post.asset_codes.first}' = ANY(code) and updated_at > '#{MAX_SPOT_LIFETIME.minutes.ago}')) and \"activatorCallsign\" = '#{post.callsign}' and (frequency = '#{round_freq}' or frequency is null or frequency = '' or frequency = '0.0' or '#{round_freq}' = '' or '#{round_freq}' = '0.0') and (mode = '#{post.mode}' or mode is null or mode = '' or '#{post.mode}'='') order by created_at desc limit 1" ]

    reuse = false
    if dups and dups.count>0
      puts "SPOTCHECK: DUPS"

      # check for exact matches within that result set
      puts "DUPS: #{dups.to_json}"
      fulldups=ConsolidatedSpot.find_by_sql [ "select * from consolidated_spots where id in (?) and code @> ARRAY[?::varchar] and code <@ ARRAY[?::varchar]", dups.map { |d| d.id }, post.asset_codes, post.asset_codes ]
      if fulldups and fulldups.count>0 # prioritise full duplicate
        dups = fulldups
        reuse = true
      else
        reuse = true
        # check that new assets overlap with old (VK/ZL)
        if post.asset_codes.all? { |item| item.match(/VK|ZL|AU|NZ/) }
          puts "SPOTCHECK: NZ/AU"

          if !Asset.overlap_all?(dups.first.code, post.asset_codes)
            puts "SPOTCHECK: No everlap"

            reuse = false
          end
        end

        # check that n-fers are all programmes that allow n-fers
        if reuse == true
          dup = dups.first
          combined_codes = (dup.code + post.asset_codes).uniq
          combined_classes = Asset.get_pnp_classes_from_codes(combined_codes)
          puts "SPOTCHECK: COM #{combined_classes.to_json}"

          repeated_classes = combined_classes.group_by { |e| e }.select { |_k, v| v.size > 1 }.keys
          puts "SPOTCHECK: REP #{repeated_classes.to_json}"

          reuse = false if !AssetType.all_allow_multi?(repeated_classes)
          puts "SPOTCHECK: REUSE #{reuse.to_json}"

        end
      end
    end

    # reuse existing spot if allowed, otherwise create new spot
    if reuse == true
      cs=dups.first
    else
      cs=ConsolidatedSpot.new
      cs.activatorCallsign = post.callsign
      cs.frequency = round_freq
      cs.mode = post.mode
    end
    cs.frequency = round_freq if round_freq and round_freq != "" and round_freq.to_d != 0
    cs.mode = post.mode if post.mode and post.mode != ""
    cs.time += [ if post.referenced_time then post.referenced_time else self.created_at end ]
    cs.callsign += [ post.updated_by_name ]
    cs.activator_raw_callsign += [ post.raw_callsign ]
    cs.is_portable = true if post.is_portable
    cs.is_qrp = true if post.is_qrp
    cs.is_mobile = true if post.is_mobile

    if !(post.asset_codes-cs.code).empty?
      as = Asset.assets_from_code(post.asset_codes.join(", "))
      types =  as.map { |a| a[:pnp_class] }
      names =  as.map { |a| a[:asset]&.full_name || a[:code] }

      cs.code += post.asset_codes
      cs.name += names 
      cs.spot_type += types
    end

    # handle unrecognised locations
    logger.debug "DEBUG - UNKNOWN LOACTION - FALLBACK"
    if cs.spot_type&.all?(&:blank?) != false
      cs.name += [ post.site ]
      cs.name.uniq!
      cs.code = [ "" ]*cs.name.length
      if cs.is_qrp == true then
        cs.spot_type = [ "QRP" ]*cs.name.length
      else
        cs.spot_type = [ "UNKNOWN" ]*cs.name.length
      end
    end

    cs.comments += [ (if post.spotter_callsign then post.spotter_callsign else post.updated_by_name end)+": "+(post.description||"") + " ("+post.created_at.strftime("%H:%M:%S")+")" ]
    cs.post_id += [ id.to_s ]

    cs.save
  end

  # Schedule delayed sending of emails
  def send_emails
    logger.error "SENDING EMAILS #{ENV['RAILS_ENV']}"
    if ENV["RAILS_ENV"] == "production"
      Resque.enqueue(SendEmails, self.id)
    end
  end

  # Sends email
  def self.send_emails_now(itemid)
    item=Item.find(itemid)
    if item and item.topic_id
      return if item.topic_id == SPOT_TOPIC #remove this once spot links are deleted
      raw_image = item.raw_image
      summary = item.summary
      subs = UserTopicLink.where(topic_id: item.topic_id)
      subs.each do |sub|
        @user = User.find_by_id(sub.user_id)
        begin
          UserMailer.subscriber_mail(item, @user).deliver_now if sub.mail and ENV["RAILS_ENV"] == "production"
        rescue
          Rails.logger.error "Failed the send email for user #{@user.callsign}"
        end
        # Only trigger notifications on alerts - spots are done in consolidated_spot.save
        @user.send_notification(summary, item.url, if @user.push_include_comments then item.comments else nil end, if @user.push_include_map then raw_image else nil end) if sub.notification and item.topic_id!=SPOT_TOPIC
      end
    end
  end
end
