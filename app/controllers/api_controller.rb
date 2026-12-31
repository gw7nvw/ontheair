# frozen_string_literal: false

# typed: false

class ApiController < ApplicationController
  include PostsHelper

  require "rexml/document"
  #  require 'asset_import_tools'

  skip_before_action :verify_authenticity_token

  def index; end

  def assettype
    respond_to do |format|
      format.js { render json: AssetType.all }
      format.json { render json: AssetType.all }
      format.html { render json: AssetType.all }
      format.csv { send_data asset_to_csv(AssetType.all), filename: "assettypes-#{Date.today}.csv" }
    end
  end

  def assetlink
    if params[:equivalents_only] then
      al=AssetLink.find_by_sql [ " select al.id, al.contained_code, al.containing_code, 1 as overlap from asset_links al inner join asset_links al2 on al.contained_code = al2.containing_code and al.containing_code = al2.contained_code inner join assets a1 on a1.code = al.contained_code inner join assets a2 on a2.code = al.containing_code where a1.is_active = true and a2.is_active = true" ]

      respond_to do |format|
        format.js { render json: al }
        format.json { render json: al }
        format.html { render json: al }
        format.csv { send_data asset_to_csv(al), filename: "assetlinks-#{Date.today}.csv" }
      end
    elsif params[:id]
      id = params[:id].upcase.tr("_", "/")
      if params[:contained_by_assets]
        respond_to do |format|
          format.js { render json: AssetLink.where(containing_code: id) }
          format.json { render json: AssetLink.where(containing_code: id) }
          format.html { render json: AssetLink.where(containing_code: id) }
          format.csv { send_data asset_to_csv(AssetLink.where(containing_code: id)), filename: "assetlinks-#{Date.today}.csv" }
        end
      else
        respond_to do |format|
          format.js { render json: AssetLink.where(contained_code: id) }
          format.json { render json: AssetLink.where(contained_code: id) }
          format.html { render json: AssetLink.where(contained_code: id) }
          format.csv { send_data asset_to_csv(AssetLink.where(contained_code: id)), filename: "assetlinks-#{Date.today}.csv" }
        end
      end

    elsif params[:asset_type] && params[:contained_by_assets]
      assetLinks = AssetLink.find_by_sql [ " select al.* from asset_links al inner join assets a on a.code = al.containing_code where a.asset_type='#{params[:asset_type]}'; " ]
      respond_to do |format|
        format.js { render json: assetLinks }
        format.json { render json: assetLinks }
        format.html { render json: assetLinks }
        format.csv { send_data asset_to_csv(assetLinks), filename: "assetlinks-#{Date.today}.csv" }
      end

    elsif params[:asset_type]
      assetLinks = AssetLink.find_by_sql [ " select al.* from asset_links al inner join assets a on a.code = al.contained_code where a.asset_type='#{params[:asset_type]}'; " ]
      respond_to do |format|
        format.js { render json: assetLinks }
        format.json { render json: assetLinks }
        format.html { render json: assetLinks }
        format.csv { send_data asset_to_csv(assetLinks), filename: "assetlinks-#{Date.today}.csv" }
      end

    else
      respond_to do |format|
        format.js { render json: AssetLink.all }
        format.json { render json: AssetLink.all }
        format.html { render json: AssetLink.all }
        format.csv { send_data asset_to_csv(AssetLink.all), filename: "assetlinks-#{Date.today}.csv" }
      end
    end
  end

  def asset
    whereclause = "true"
    base_filename = "assets"

    whereclause = "is_active is true" unless params[:is_active]

    whereclause = "safecode = '#{params[:code]}'"  if params[:code]

    whereclause += " and minor is not true" unless params[:minor]

    if params[:asset_type] && (params[:asset_type] != "") && (params[:asset_type] != "all")
      asset_type = params[:asset_type]
      base_filename = params[:asset_type].strip
    end

    if params[:updated_since]
      whereclause += " and updated_at > '" + params[:updated_since] + "'"
    end

    if asset_type then
      whereclause += " and asset_type = '" + asset_type + "'"
    elsif not params[:code]
      ats=AssetType.where(is_zlota: true)
      whereclause += " and asset_type in ("+ats.map { |at| "'"+at.name+"'" }.join(", ")+")"
    end

    @searchtext = params[:searchtext] || ""
    if params[:searchtext]
      whereclause = whereclause + " and (lower(name) like '%%" + @searchtext.downcase + "%%' or lower(code) like '%%" + @searchtext.downcase + "%%')"
    end

    @assets = Asset.find_by_sql [ "select id, url, asset_type, code, name,location,altitude,minor,is_active,region,created_at, updated_at,old_code,area from assets where " + whereclause ]

    respond_to do |format|
      format.js { render json: @assets }
      format.json { render json: @assets }
      format.html { render json: @assets }
      format.csv { send_data asset_to_csv(@assets), filename: "#{base_filename}-#{Date.today}.csv" }
      format.gpx { send_data asset_to_gpx(@assets), filename: "#{base_filename}-#{Date.today}.gpx" }
    end
  end

  def alert_index
    start_time = 1.year.ago
    if params[:start_time] then
      start_time=params[:start_time].to_time
    end

    if params[:zlota_only] then
      act_type_array = ['ZLOTA']
    elsif params[:aus_only] then
      act_type_array = ['SIOTA', 'AUSP', 'SANPCPA', 'KRMNPA']
    elsif params[:act_type] then
      act_type_array = if params[:act_type].present?
        requested = params[:act_type].split(",").map(&:strip)
        AssetType.where(pnp_class: requested).pluck(:pnp_class).uniq
      else
        []
      end
    end

    base_query = ConsolidatedAlert
      .select(
        :id,
        :comments,
        "act_time AS referenced_time",
        :duration,
        "UNNEST(name) AS s_name",
        "UNNEST(code) AS s_reference",
        "UNNEST(act_type) AS s_act_type",
        "CAST( COALESCE( SUBSTRING(frequency FROM '[0-9]+(?:\\\.[0-9]+)?|\\\.[0-9]+'), '0') AS NUMERIC) * 1000 AS frequency", 
        :mode,
        "act_callsign AS activator",
        "updated_at AS created_time",
        :post_id
      )
      .where("updated_at > ?", start_time)
      .where("(act_time + (interval '1 hour' * duration::numeric)) > ?", 1.day.ago)

    alerts = ConsolidatedAlert.from(base_query, :consolidated_alerts)
    alerts = alerts.where(s_act_type: act_type_array) if act_type_array.present?
    alerts = alerts.where('post_id::integer >0') if !params[:include_external] #local posts have +ve id, external alerts have -ve id
    alerts = alerts.limit(2000)

    logger.debug alerts.to_json
    alerts_hash = alerts.map do |alert|
      {
        id: alert.id,
        comments: alert.comments,
        referenced_time: alert.referenced_time,
        duration: alert.duration.to_f,
        name: alert.s_name,
        reference: alert.s_reference,
        act_type: alert.s_act_type,
        frequency: alert.frequency,
        mode: alert.mode,
        activator: alert.activator,
        created_time: alert.created_time
      }
    end

    respond_to do |format|
      format.js { render json: alerts_hash }
      format.json { render json: alerts_hash }
      format.html { render json: alerts_hash }
      format.csv { send_data asset_to_csv(alerts_hash), filename: "alerts-#{Time.now.strftime("%Y-%m-%dT%H:%M:%SZ")}.csv" }
    end
  end

  def spot
    start_time = 2.hours.ago
    if params[:start_time] then
      start_time=params[:start_time].to_time
    end

    frequency_sql = <<~SQL.squish
      CAST(
        COALESCE(substring(frequency FROM '(?:[0-9]+\\.?[0-9]*|\\.[0-9]+)'), '0')
        AS NUMERIC
      ) * 1000 AS frequency
    SQL

#    spots = Post
#      .joins("INNER JOIN items ON items.item_type = 'post' AND items.item_id = posts.id")
#      .joins("INNER JOIN users ON users.id = posts.created_by_id")
#      .joins("CROSS JOIN LATERAL UNNEST(posts.asset_codes) AS unnested(reference)")
#      .where(items: { topic_id: SPOT_TOPIC })
#      .where("posts.updated_at > ?", start_time)
#      .select(
#        "posts.id",
#        "posts.description AS comments",
#        "posts.referenced_time",
#        Arel.sql("rtrim(posts.site, '; ') AS name"),
#        "unnested.reference",
#        Arel.sql(frequency_sql),
#        "posts.mode",
#        "posts.callsign AS activator",
#        "users.callsign AS spotter"
#      )
#      .order("posts.updated_at DESC")
#      .limit(200)
#
      act_type_array=[] 
      if params[:zlota_only] then
        act_type_array = ['ZLOTA']
      elsif params[:aus_only] then
        act_type_array = ['SIOTA', 'AUSP', 'SANPCPA', 'KRMNPA']
      elsif params[:act_type] then
        act_type_array = if params[:act_type].present?
          requested = params[:act_type].split(",").map(&:strip)
          AssetType.where(pnp_class: requested).pluck(:pnp_class).uniq
        else
          []
        end
      end

      base_query = ConsolidatedSpot
      .where("updated_at > ?", start_time)
      .select(
        :id,
        "post_id[cardinality(post_id)] as s_post_id",
        %q{substring(comments[cardinality(comments)] FROM ':\s*(.*?)\s*\(') as s_comments},
        "created_at as referenced_time",
        "unnest(name) as s_name",
        "unnest(code) as s_code",
        "unnest(spot_type) as s_act_type",
        Arel.sql(frequency_sql),
        :mode,
        '"activatorCallsign" AS activator',
        "callsign[cardinality(callsign)] AS spotter"
      )
      .order("updated_at DESC")

      spots = ConsolidatedSpot.from(base_query, :consolidated_spots)
      spots = spots.where(s_act_type: act_type_array) if act_type_array.present?
      spots = spots.where('s_post_id::integer >0') if !params[:include_external] #local posts have +ve id, external alerts have -ve id

      spots = spots.limit(200)
   
      spots_hash = spots.map do |spot|
        {
          id: spot.id,
          comments: spot.s_comments,
          referenced_time: spot.referenced_time,
          name: spot.s_name,
          reference: spot.s_code,
          act_type: spot.s_act_type,
          frequency: spot.frequency,
          mode: spot.mode,
          activator: spot.activator,
          spotter: spot.spotter,
        }
      end

      
      respond_to do |format|
      format.js { render json: spots_hash }
      format.json { render json: spots_hash }
      format.html { render json: spots_hash }
      format.csv { send_data asset_to_csv(spots_hash), filename: "spots-#{Time.now.strftime("%Y-%m-%dT%H:%M:%SZ")}.csv" }
    end
  end

  def spot_post
    if api_authenticate(params)
      user = User.find_by(callsign: params[:userID].upcase)
      if !user or (user.read_only and !user.is_machine) then
        res = { success: false, message: "Insufficient permissions" }
      else
        user = User.find_by(callsign: params[:userID].upcase)
        res = { success: true, message: "Thanks for the data!" }
        p = Post.new
        p.callsign = params[:activator] || ""
        if user.is_machine then
          p.spotter_callsign = params[:spotter] || ""
        else
          p.spotter_callsign = user.callsign
        end
        p.freq = params[:frequency].to_f/1000
        p.mode = params[:mode] || ""
        p.created_by_id = user.id
        p.updated_by_id = user.id
        p.description = params[:comments] || ""
        if !user then
          user = User.find_by(callsign: "GUEST")
          p.description = p.description + " (via "+params[:spotter]+")"
        end
        asset_code = params[:reference] || ""
        assets = Asset.assets_from_code(asset_code)
        if !assets || assets.count.zero? || assets.first[:code].nil?
          puts "Asset not known:" + asset_code + " ... trying to continue"
          a_code = asset_code.upcase
          a_codes = [asset_code.upcase]
          a_name = "[#{asset_code.upcase}]"
          a_ext = false
        else
          a_code = assets.first[:code]
          a_codes = assets.map { |a| a[:code] }
          a_name = assets.first[:name]
          a_ext = assets.first[:external]
        end
  
        if params[:do_not_lookup] then p.do_not_lookup=true end
        if params[:do_not_publish] then p.do_not_publish=true end
        p.asset_codes=a_codes
        debug = p.description.upcase["DEBUG"] ? true : false
        al_date = Time.now.in_time_zone("UTC").strftime("%Y-%m-%d")
        al_time = Time.now.in_time_zone("UTC").strftime("%H:%M")
        p.referenced_time = (al_date + " " + al_time + " UTC").to_time
          p.referenced_date = (al_date + " 00:00:00 UTC").to_time
        p.updated_at = Time.now
        p.title = "SPOT: " + p.callsign + " spotted portable at " + a_name + " [" + a_code + "] on " + p.freq.to_s + "/" + p.mode + " at " + Time.now.in_time_zone("Pacific/Auckland").strftime("%Y-%m-%d %H:%M") + "NZ"
        topic_id = if debug
                         TEST_SPOT_TOPIC
        else
                         SPOT_TOPIC
        end
        success = p.save
        if success
          if a_ext == false
            p.add_map_image
            success = p.save
          end
  
            item = Item.new
          item.topic_id = topic_id
          item.item_type = "post"
          item.item_id = p.id
          item.save
          if ENV["RAILS_ENV"] == "production"
            item.send_emails unless p.do_not_publish
            else
            Item.send_emails_now(item.id) unless p.do_not_publish
          end
        else
          puts "Bad spot"
          res = { success: false, message: u.errors.first.to_s }
        end
      end
    else
      puts "Authentication failed"
      res = { success: false, message: "Authentication failed or insufficient permissions!" }
    end
    render json: res
  end

  def logs_post
    if api_authenticate_write(params)
      user = User.find_by(callsign: params[:userID].upcase)
      res = { success: true, message: "Thanks for the data!" }
      @upload = Upload.new
      @upload.doc = params[:file]
      @upload.save
      logfile = File.read(@upload.doc.path)
      logs = Log.import("adif", user, logfile, user)

      @upload.destroy
      if logs[:success] == false
        res = { success: false, message: logs[:errors].join(", ") }
      end
      if (logs[:success] == true) && logs[:errors] && (logs[:errors].count > 0)
        res = { success: false, message: "Warnings: " + logs[:errors].join(", ") }
      end
    else
      res = { success: false, message: "Login failed or insufficient permissions using supplied credentials" }
    end
    render json: res
  end

  ###############################################################
  #                                                             #
  # APIs inherited from PnP start here                          #
  #                                                             #
  ###############################################################

  # SITES - replace this with a static file on scheduled job
  # def show_asset
  #  send_file Rails.root.join('path/to/your/file.ext'), type: 'text/html', disposition: 'inline'
  # end
  def pnp_sites
    respond_to do |format|
      format.js { send_file Rails.root.join("public/assets/sites.json"), type: "application/json", disposition: "inline" }
      format.json { send_file Rails.root.join("public/assets/sites.json"), type: "application/json", disposition: "inline" }
      format.html { send_file Rails.root.join("public/assets/sites.json"), type: "application/json", disposition: "inline" }
      format.csv { send_file Rails.root.join("public/assets/sites.csv"), type: "text/csv", disposition: "inline" }
    end
  end

  def pnp_getuserkey
    # PIN - preferred
    user = User.find_by(callsign: params[:callsign].upcase, pin: params[:pin].upcase)
    # APIKey
    user = User.find_by(callsign: params[:callsign].upcase, pnp_APIKey: params[:pin]) if !user
    user = User.find_by(pnp_username: params[:callsign], pnp_APIKey: params[:pin]) if !user
    # Password
    if !user
      user ||= User.find_by(callsign: params[:callsign].upcase)
      user = nil if !(user && user.authenticate(params[:pin]))
    end


    if user then res = user.pin else res = "FALSE" end

    render plain: res
  end

  def pnp_check
    activations = ConsolidatedSpot.find_by_sql [ "select max(updated_at) as updated_at from consolidated_spots;" ]
    sota_activations = ConsolidatedSpot.find_by_sql [ "select max(updated_at) as updated_at from consolidated_spots where 'SOTA' = ANY(spot_type);" ]
    wwff_activations = ConsolidatedSpot.find_by_sql [ "select max(updated_at) as updated_at from consolidated_spots where 'WWFF' = ANY(spot_type);" ]
    # Fetch all max updated_at timestamps grouped by pnp_class in a single query
    results = Asset.find_by_sql([
      "SELECT at.pnp_class, MAX(a.updated_at) AS max_updated_at
       FROM assets a
       INNER JOIN asset_types at ON at.name = a.asset_type
       WHERE at.name != 'all'
       GROUP BY at.pnp_class"
    ])

    sites = Asset.find_by_sql [ "select max(updated_at) as updated_at from assets" ]

    # Hand roll a PnP style CHECK result
    res = [
      { Class: "ACTIVATIONS", LastUpdate: activations.first.updated_at.to_i.to_s },
      { Class: "ActivationsLastUpdate", LastUpdate: activations.first.updated_at.to_i.to_s },
      { Class: "LastSotaActivation", LastUpdate: sota_activations.first.updated_at.to_i.to_s },
      { Class: "LastWWFFActivation", LastUpdate: wwff_activations.first.updated_at.to_i.to_s },
      { Class: "USERS", LastUpdate: "0" },
      { Class: "SITES", LastUpdate: sites.first.updated_at.to_i.to_s },
      { Class: "IOTA", LastUpdate: "1682308190" },
      { Class: "SHIRES", LastUpdate: "1781422821" }
    ]
    results.each_with_object({}) do |row, hash|
      res.push({ Class: row.pnp_class, LastUpdate: row.max_updated_at.to_i.to_s })
      res.push({ Class: "PARKS", LastUpdate: row.max_updated_at.to_i.to_s }) if row.pnp_class=="WWFF"
    end

    render json: res
  end

  def pnp_close
   logger.debug "Incoming request: #{request.format}"
    lat = params[:lat]
    long = params[:long]
    res = Asset.get_pnp_close(lat, long)
    # REQUIRES following function in POSTGRES
    # CREATE OR REPLACE FUNCTION ST_CardinalDirection(azimuth float8) RETURNS character varying AS
    # $BODY$SELECT CASE
    #   WHEN $1 < 0.0 THEN 'less than 0'
    #   WHEN degrees($1) < 22.5 THEN 'N'
    #   WHEN degrees($1) < 67.5 THEN 'NE'
    #   WHEN degrees($1) < 112.5 THEN 'E'
    #   WHEN degrees($1) < 157.5 THEN 'SE'
    #   WHEN degrees($1) < 202.5 THEN 'S'
    #   WHEN degrees($1) < 247.5 THEN 'SW'
    #   WHEN degrees($1) < 292.5 THEN 'W'
    #   WHEN degrees($1) < 337.5 THEN 'NW'
    #   WHEN degrees($1) <= 360.0 THEN 'N'
    # END;$BODY$ LANGUAGE sql IMMUTABLE COST 100;
    # COMMENT ON FUNCTION ST_CardinalDirection(float8) IS 'input azimuth in radians; returns N, NW, W, SW, S, SE, E, or NE';

    render json: res
  end

  def pnp_single_callsign
    id=params[:id] || "invalidrecord"
    res = User.find_by_sql [ %Q(select callsign as "callSign", firstname as name, '' as "alsoKnownAs", '0000-00-00' as "lastDate", '2026-06-01' as "lastUpdateDate" from users where firstname is not null and activated = true and callsign=? ), id.upcase ]

    render json: res
  end

  def pnp_callsign
    res = User.find_by_sql [ %Q(select callsign as "callSign", firstname as name, '' as "alsoKnownAs", '0000-00-00' as "lastDate", '2026-06-01' as "lastUpdateDate" from users where firstname is not null and activated = true and callsign ~ '.[A-Z]+[0-9]+[A-Z]+') ]

    render json: res
  end

  def pnp_gridsquare
    lat = params[:lat]
    long = params[:long]

    a=Asset.new
    a.location="point(#{long} #{lat})"
    name = a.maidenhead

    render plain: name
  end

  def pnp_shiresid
    lat = params[:lat]
    long = params[:long]

    # get list of closest assets by location and boundary
    shires = District.get_pnp_shiresid(lat, long)
    name = ""
    name = shires.first["name"] if shires and shires.count>0

    render plain: name
  end

  def pnp_summitid
    lat = params[:lat]
    long = params[:long]

    res = Asset.get_pnp_summitid(lat, long)

    logger.debug res.to_json
    if res and res.count>0
      res=res.first
      name = "(#{res["code"]}) #{res["name"].gsub(',', ';')}"
    else
      name = "Currently not within a summit AZ"
    end

    render plain: name
  end

  def pnp_parkid
    lat = params[:lat]
    long = params[:long]

    res = Asset.get_pnp_parkid(lat, long)

    logger.debug res.to_json
    if res and res.count>0
      res=res.first
      name = "(#{res["code"]}) #{res["name"].gsub(',', ';')}"
    else
      name = "Currently not within a Park"
    end

    render plain: name
  end


  def pnp_within
    lat = params[:lat]
    long = params[:long]

    res = Asset.get_pnp_within(lat, long)
    render json: res
  end


  def pnp_sites_by_class
    dxccs = [ "ZL", "VK" ]
    res = []
    minor = false
    minor = true if params[:minor]
    if params[:id].downcase == "shires"
      res = District.generate_pnp_sites(dxccs)
    elsif params[:id].downcase == "iota"
      res = JSON.parse(IOTA_JSON)
    else
      asset_types = AssetType.where("pnp_class ilike '#{params[:id]}'")
      if asset_types and asset_types.count>0
        asset_type = asset_types.first
        where_query = asset_type.pnp_class.upcase
        res = Asset.generate_pnp_sites(dxccs, where_query, file: nil, minor: minor)
      end
    end
    raw_json = res.to_json.gsub("/", '\\/')
    render json: raw_json
  end

  # GET SPOTS
  def pnp_all
    #    portalog = true if request and request.user_agent and request.user_agent.match('okhttp/3.12.12')

    zone = "ALL"
    zone = params[:zone].upcase if params[:zone]
    zone = params[:continent].upcase if params[:continent]
    duration = 120

    duration = params[:id].to_i if params[:id]
    start_time = duration.minutes.ago.utc.iso8601
    logger.debug "START: #{start_time}"
    raw_json = ConsolidatedSpot.get_pnp_spots(start_time, zone)

    render json: raw_json
  end

  # PNP post alert
  def pnp_post_alert
    if params and params.first and params.first.last.nil? then
      logger.debug "Looks like a VKPortaLog JSON Srting POST"
      # VKPortaLog - JSON
      parstr = params.first
      parstr = parstr.first
      parstr = JSON.parse(parstr)
      params=parstr.transform_keys(&:to_sym)
    elsif params==[] or params.nil? or params.blank?
      # Parameterised - do nothing
      logger.debug "Looks like a iPnP parameterised POST"
      parstr = request.raw_post
      parstr = JSON.parse(parstr)
      params=parstr.transform_keys(&:to_sym)
    else
      # hopefully we got some real params as the API is designed to do!
    end

    logger.debug params.to_json
    if api_authenticate_write(params)
      user = User.find_by(callsign: params[:userID].upcase)
      res = { success: true, message: "Thanks for the data!" }
      p = Post.new
      p.callsign = params[:actCallsign] || ""
      p.freq = params[:actFreq].to_f
      p.mode = params[:actMode] || ""
      p.created_by_id = user.id
      p.updated_by_id = user.id
      p.is_qrp = true if params[:actClass]&.upcase == 'QRP'
      p.description = params[:actComments] || ""
      asset_code = params[:actSite] || ""
      assets = Asset.assets_from_code(asset_code)
      if !assets || assets.count.zero? || assets.first[:code].nil?
        logger.error "Asset not known:" + asset_code + " ... trying to continue"
        a_code = asset_code.upcase
        a_codes = [asset_code.upcase]
        a_name = "#{asset_code.upcase}"
        a_ext = false
      else
        a_code = assets.first[:code]
        a_codes = assets.map { |a| a[:code] }
        a_name = assets.first[:name]
        a_ext = assets.first[:external]
      end

      if params[:do_not_lookup] then p.do_not_lookup=true end
      if params[:do_not_publish] then p.do_not_publish=true end
      p.asset_codes=a_code != "" ? a_codes : []
      debug = p.description.upcase["DEBUG"] ? true : false
      al_date = params[:alDate]
      al_time = params[:alTime]
      p.referenced_time = (al_date + " " + al_time + " UTC").to_time
      p.referenced_date = (al_date + " 00:00:00 UTC").to_time
      p.duration = 1
      p.updated_at = Time.now
      p.title = "ALERT: " + p.callsign + " going portable at " + a_name + "[" + a_code + "] on " + p.freq.to_s + "/" + p.mode + " at " + p.referenced_time.strftime("%Y-%m-%d %H:%M") + "UTC"
      topic_id = if debug
                       TEST_ALERT_TOPIC
      else
                       ALERT_TOPIC
      end
      success = p.save
      if success
        if a_ext == false
          p.add_map_image
          success = p.save
        end

        item = Item.new
        item.topic_id = topic_id
        item.item_type = "post"
        item.item_id = p.id
        item.save
        if ENV["RAILS_ENV"] == "production"
          item.send_emails unless p.do_not_publish
        else
          Item.send_emails_now(item.id) unless p.do_not_publish
        end

      else
        logger.error "Bad alert"
        res = { success: false, message: u.errors.first.to_s }
      end

    else
      logger.error "Authentication failed"
      res = { success: false, message: "Authentication failed or insufficient permissions!" }
    end
    logger.debug res.to_json
    render json: res
  end

  # PNP post spot
  def pnp_spot
    # handle both PnP and VKPortaLog
    logger.debug params.to_json
    logger.debug request.raw_post
    if params and params.first and params.first.last.nil? then
      logger.debug "Looks like a VKPortaLog JSON Srting POST"
      # VKPortaLog - JSON
      parstr = params.first
      parstr = parstr.first
      parstr = JSON.parse(parstr)
      params=parstr.transform_keys(&:to_sym)
    elsif params==[] or params.nil? or params.blank?
      # Parameterised - do nothing
      logger.debug "Looks like a iPnP parameterised POST"
      parstr = request.raw_post
      parstr = JSON.parse(parstr)
      params=parstr.transform_keys(&:to_sym)
    else
      # hopefully we got some real params as the API is designed to do!
    end
    logger.debug params.to_s
    if api_authenticate(params)
      user = User.find_by(callsign: params[:userID].upcase)
      if !user or (user.read_only and !user.is_machine) then
        res = { success: false, message: "Insufficient permissions" }
      else
        res = { success: true, message: "Thanks for the data!" }
        p = Post.new
        p.callsign = params[:actCallsign] || ""
        if user.is_machine then
          p.spotter_callsign = params[:spotter] || ""
        else
          p.spotter_callsign = user.callsign
        end

        p.is_qrp = true if params[:actClass]&.upcase == 'QRP'
        p.freq = params[:freq].to_f
        p.mode = params[:mode] || ""
        p.created_by_id = user.id
        p.updated_by_id = user.id
        p.description = params[:comments] || ""
        if !user then
          user = User.find_by(callsign: "GUEST")
          p.description = p.description + " (via "+params[:spotter]+")"
        end
        asset_code = params[:actSite] || ""
        assets = Asset.assets_from_code(asset_code)
        if !assets || assets.count.zero? || assets.first[:code].nil?
          logger.error "Asset not known:" + asset_code + " ... trying to continue"
          puts "Asset not known:" + asset_code + " ... trying to continue"
          a_code = asset_code.upcase
          a_codes = [asset_code.upcase]
          a_name = "#{asset_code.upcase}"
          a_ext = false
        else
          a_code = assets.first[:code]
          a_codes = assets.map { |a| a[:code] }
          a_name = assets.first[:name]
          a_ext = assets.first[:external]
        end
  
        if params[:do_not_lookup] then p.do_not_lookup=true end
        p.asset_codes=a_codes
        debug = p.description.upcase["DEBUG"] ? true : false
        al_date = Time.now.in_time_zone("UTC").strftime("%Y-%m-%d")
        al_time = Time.now.in_time_zone("UTC").strftime("%H:%M")
        p.referenced_time = (al_date + " " + al_time + " UTC").to_time
        p.referenced_date = (al_date + " 00:00:00 UTC").to_time
        p.updated_at = Time.now
        p.title = "SPOT: " + p.callsign + " spotted portable at " + a_name + "[" + a_code + "] on " + p.freq.to_s + "/" + p.mode + " at " + Time.now.in_time_zone("Pacific/Auckland").strftime("%Y-%m-%d %H:%M") + "NZ"
        topic_id = if debug
                         TEST_SPOT_TOPIC
        else
                         SPOT_TOPIC
        end
        success = p.save
        if success
          if a_ext == false
            p.add_map_image
            success = p.save
          end
  
          item = Item.new
          item.topic_id = topic_id
          item.item_type = "post"
          item.item_id = p.id
          item.save
          item.send_emails
        else
          logger.error "Bad spot"
          res = { success: false, message: u.errors.first.to_s }
        end
      end
    else
      logger.error "Authentication failed"
      res = { success: false, message: "Authentication failed!" }
    end
    logger.debug res.to_json
    render json: res
  end

  def pnp_delete_spot
    logger.debug params.to_json
    logger.debug request.raw_post
    res = { success: true, message: "We do not support spot deletion at this time"  }
    render json: res
  end
  def pnp_vk
    params[:zone]="OC"
    pnp_all
  end

  def pnp_check_spots
    spots = ConsolidatedSpot.find_by_sql [ "select max(updated_at) as updated_at from consolidated_spots;" ]
    spot=spots.first
    res = [ { ActivationsLastUpdate: spot.updated_at.to_i } ]
    render json: res
  end

  def pnp_alerts
    zone = "ALL"
    zone = params[:zone].upcase if params[:zone]
    zone_query = " and continent = '#{zone}'" if zone != "ALL"

    # need to store country in alert and use to filter here
    hota_alerts = Post.find_by_sql [ " select p.*, i.id as item_id from posts p inner join items i on i.item_id=p.id and i.topic_id=1 and i.item_type='post' and ((p.referenced_date + interval '1 hours' * duration::numeric) > '#{(Time.now - 1.days).strftime("%Y-%m-%d %H:%M")}' or p.referenced_date > '#{(Time.now - 1.days).strftime("%Y-%m-%d %H:%M")}')" ]

    all_alerts = ExternalAlert.import_hota_alerts(hota_alerts)
    if zone && (zone != "ALL")
      all_alerts = all_alerts.select { |alert| DxccPrefix.continent_from_call(alert[:activatingCallsign]) == zone }
    end

    all_alerts += ExternalAlert.find_by_sql [ " select * from external_alerts where (starttime >'#{Time.now - 1.days}' or (starttime + interval '1 hours' * duration::numeric) >'#{Time.now - 1.days}') #{zone_query} order by starttime desc " ]

    if all_alerts then all_alerts = all_alerts.sort_by { |hsh| hsh[:starttime].to_s }.reverse! end

    res = to_pnp_alerts(all_alerts)
    render json: res
  end

  def pnp_verifyuser
    res = '"FALSE"'
    if api_authenticate(params)
      user = User.find_by(callsign: params[:userID].upcase)
      user = User.find_by(pnp_username: params[:userID]) if !user
      res='"TRUE"' if user
    end
    render plain: res
  end

  private

  def upload_params
    params.require(:item).permit(:file)
  end

  def api_authenticate(params)
    valid = false

    if params[:userID] && params[:APIKey]
      user=User.find_by(callsign: params[:userID].upcase, pin: params[:APIKey].upcase, activated: true)
      user=User.find_by(callsign: params[:userID].upcase, pnp_APIKey: params[:APIKey].upcase, pnp_imported: true) if !user
      user=User.find_by(pnp_username: params[:userID], pnp_APIKey: params[:APIKey].upcase, pnp_imported: true) if !user

      valid = true if user
    end
    valid
  end

  def api_authenticate_write(params)
    valid = false

    if params[:userID] && params[:APIKey]
      user=User.find_by(callsign: params[:userID].upcase, pin: params[:APIKey].upcase, activated: true)
      user=User.find_by(callsign: params[:userID].upcase, pnp_APIKey: params[:APIKey].upcase, pnp_imported: true) if !user
      user=User.find_by(pnp_username: params[:userID], pnp_APIKey: params[:APIKey].upcase, pnp_imported: true) if !user

      valid = true if user and !user.read_only
    end
    valid
  end

  def to_pnp_alerts(alerts)
    pnp_alerts=[]
    alerts.each do |alert|
      pnp_alert={}
      pnp_alert[:alID] = alert.id
      pnp_alert[:WWFFID] = alert.get_codes.first if alert.programme!='QRP'
      pnp_alert[:actSiteID] = alert.get_codes.first
      pnp_alert[:allAssetCodes] = alert.get_codes
      pnp_alert[:CallSign] = alert.activatingCallsign
      pnp_alert[:Class] = alert.programme
      pnp_alert[:Location] = alert.name
      pnp_alert[:alDay] = "0"
      pnp_alert[:alTime] = alert.starttime.strftime("%Y-%m-%d %H:%M:%S")
      pnp_alert[:Freq] = alert.frequency
      pnp_alert[:MODE] = alert.mode
      pnp_alert[:Comments] = alert.comments
      pnp_alert[:Duration] = alert.duration
      pnp_alerts.push(pnp_alert)
    end
    pnp_alerts
  end

  def to_pnp_spots(spots)
    pnp_spots=[]
    spots.each do |spot|
      index = 0
      spot_count = spot.code.count
      while index < spot_count
        if spot.time[index] then
          pnp_spot={}
          pnp_spot[:actTime] = spot.time[index]
          pnp_spot[:actID] = spot.id.to_s
          pnp_spot[:actSiteID] = spot.code[index]
          pnp_spot[:ID] = spot.code[index]
          pnp_spot[:actCallsign] = spot.activatorCallsign
          pnp_spot[:actMode] = spot.mode
          pnp_spot[:actFreq] = spot.frequency
          pnp_spot[:actClass] = spot.spot_type[index]
          case spot.spot_type[index]
          when "SOTA", "SIOTA", "SHIRES", "ZLOTA"
            pnp_spot[:actLocation] = spot.code[index]
            pnp_spot[:altLocation] = spot.name[index]
          else
            pnp_spot[:actLocation] = spot.name[index]
          end
          # remove (##:##:##) at end and everything up to first :
          pnp_spot[:actComments] = (spot.comments[index] || "").gsub(/\(\d{2}\:\d{2}\:\d{2}\)/, "").gsub(/^([^:]*):/, "").strip
          pnp_spot[:actSpoter] = spot.callsign[index]
          wwff_code = ""
          wwff_code = spot.code[index] if spot.code[index].match(WWFF_REGEX)
          pnp_spot[:WWFFid] = wwff_code
          pnp_spots.push(pnp_spot)
        end
        index += 1
      end
    end
  (pnp_spots.sort_by { |spot| spot[:actTime] }).reverse
  end
end
