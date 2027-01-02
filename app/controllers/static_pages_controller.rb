# frozen_string_literal: true

# typed: false

class StaticPagesController < ApplicationController
  include ApplicationHelper

  before_action :signed_in_user, only: %i[ack_news admin_stats recent results]

  def ack_news
    if current_user
      #      current_user.hide_news_at = Time.now
      current_user.update_column(:hide_news_at, Time.now)

      current_user.reload
    end
    home
  end

  def admin_stats
    if current_user.is_web_admin then
      @memstats=`top -b -o %MEM -n 1 | head -n 5`
      @diskstats = `df -k`
      @resque_workers = `ps -ef | grep Waiting | grep -v grep`
      @as = AdminSettings.last
    else
      flash[:error]="You do not have permission to view this page"
      redirect_to "/"
    end
  end

  def dxcc
    session[:dxcc]=params[:dxcc].upcase
    @current_country = session[:dxcc]
    if current_user
      current_user.dxcc=session[:dxcc]
      current_user.save
    end
    home
  end

  def home
    # do not allow bots to peruse all pages or use filters
    if request.env["bot"] == "suspected_bot" or request.env["bot"] == "confirmed_bot"
      params.slice!(:page, :controller, :action)
      flash[:warning]="Your IP address has been flagged as a suspected automated bot. You can only access pages permitted by our robots ploicy. Search / filter will be disabled. Sign in, or click on the Spots link and complete the challenge to confirm that you are human."
    end

    spots
    ack_time = current_user.hide_news_at if current_user
    ack_time ||= "1900-01-01"
    @static_page = true
    @dxcc = @current_country
    @asset_type_filter = "('all')"
    @asset_type_filter = "('all', 'silo', 'sanpcpa park', 'krmnpa park', 'illw lighthouse', 'ausparks park')" if @dxcc=="ZL"
    @asset_type_filter = "('park', 'lake', 'lighthouse', 'island', 'hut', 'volcano', 'all')" if @dxcc=="VK"
    @site_title_unquoted = "... On The Air"
    @site_title_unquoted = "ZL "+@site_title_unquoted if @current_country=="ZL"
    @site_title_unquoted = "VK "+@site_title_unquoted if @current_country=="VK"
    @site_title_quoted="'"+@site_title_unquoted+"'"

    if @dxcc=="VK" then
      @items = Item.where(topic_id: VK_NEWS_TOPIC)
        .where(item_type: 'post')
        .where('created_at>?',ack_time)
        .order('created_at DESC')
        .limit(4)
      render "vk_home"
    else
      @max_rows = 30
      results
      @users = @full_users

      @brief = true
      recent

      # 1. Preload the award links along with their Award records in 1 query (eliminates N+1 Award Load)
      recent_links = AwardUserLink.includes(:award).where("created_at > ?", ack_time).to_a

      # 2. Group by user_id for instant O(1) lookup in the view
      @awards_by_user_id = recent_links.group_by(&:user_id)

      # 3. Fetch the matching users in 1 query
      @award_users = if @awards_by_user_id.any?
                 User.where(id: @awards_by_user_id.keys).order(:callsign).limit(20).to_a
               else
                 []
               end

      @items = Item.where(topic_id: NEWS_TOPIC)
        .where(item_type: 'post')
        .where('created_at>?',ack_time)
        .order('created_at DESC')
        .limit(4)
      render "home"
    end
  end

  def recent
    if @brief
      logger.debug "HERE!!!!"
      @fulllogs = Log.where("asset_codes != '{}'").order('date desc').limit(20)
    else
      @fulllogs = Log.all.order('date desc') 
    end
    if @brief then 
      @logs = @fulllogs
    else
      @logs = @fulllogs.paginate(per_page: 20, page: params[:page]) 
    end
    Asset.preload_codes(@logs.flat_map(&:asset_codes).compact.uniq)
    Log.preload_activity_stats(@logs)
  end

  def results
    @max_rows ||= 2000

    @scoreby = safe_param(params[:scoreby])
    @scoreby = "bagged" if !@scoreby || (@scoreby == "")

    @static_page = true
    @sortby = safe_param(params[:sortby])
    @cats = AssetType.where(keep_score: true).order(:name)
    if !@sortby || (@sortby == "")
      @sortby = @cats[rand(0..@cats.count - 1)].name
    end
    if @scoreby == "qualified"
      scorefield = "qualified_count_total"
    elsif @scoreby == "activated"
      scorefield = "activated_count_total"
    elsif @scoreby == "chased"
      scorefield = "chased_count_total"
    else
      scorefield = "score"
      @scoreby = "bagged"
    end

    @full_users = User.users_with_assets(@sortby, scorefield, @max_rows)
    @users = @full_users.paginate(per_page: 40, page: params[:page])
  end

  def help
    @items = Item.where(topic_id: HELP_TOPIC).order(:created_at).reverse
  end

  def faq
    @items = Item.where(topic_id: FAQ_TOPIC).order(:created_at).reverse
  end

  def spot_history
    @start_date = params[:start_date] if params[:start_date]
    @end_date = params[:end_date] if params[:end_date]
    @this_dxcc = params[:dxcc][:prefix] if params[:dxcc]
    @activator = params[:activator].upcase if params[:activator]
    @reference = params[:reference].upcase if params[:reference]
    @programme = params[:programme][:name] if params[:programme]

    blank_search = true if !@start_date
    # defaults
    @start_date = 24.hours.ago.to_date if !@start_date
    @end_date = Time.now.to_date if !@end_date
    @this_dxcc=@current_country if !@this_dxcc
    @dxcc="All" if !@this_dxcc
    @activator="*" if !@activator or @activator.strip==""
    @reference="*" if !@reference or @reference.strip==""
    @programme="All" if !@programme
    spots=[]
    iso_code=""
    if @this_dxcc == "VK" then
      iso_code = "AU"
    elsif @this_dxcc == "ZL"
      iso_code = "NZ"
    end
    spots = ConsolidatedSpot.where(%Q{date_trunc('day',created_at)>='#{@start_date}' and date_trunc('day',updated_at) <='#{@end_date}' and ('#{@programme}' = ANY(spot_type) or '#{@programme}' = 'All') and (ARRAY_TO_STRING(code,' ') like '%#{@this_dxcc.gsub('All', '')}%' or ARRAY_TO_STRING(code, ' ') like '%#{iso_code}%') and "activatorCallsign" like '#{@activator.gsub("*", "%")}' and ('#{@reference}'=ANY(code)  or '#{@reference}'='*')}).order(updated_at: :desc) if !blank_search
    @spot_count = spots.count
    @all_spots = spots[0..199]
  end

  def spot_panel
    spots
  end

  def spots
    alerts

    hoursago = 1
    hoursago = params[:hoursago].to_i if params[:hoursago]

    onehourago = Time.at(Time.now.to_i - 60 * 60 * hoursago).in_time_zone("UTC").to_s

    @zone = "OC"
    @zone = params[:zone] if params[:zone]

    # read spots from db
    @all_spots = ConsolidatedSpot.where("updated_at>?",1.hour.ago)
    @all_spots = @all_spots.where(continent: @zone) if @zone != "all"

    if params[:class].present?
      @class = params[:class]
      classes = @class.upcase.split(/[^A-Z0-9]+/).reject(&:blank?)
      @all_spots = @all_spots.where("spot_type && ARRAY[?]::varchar[]", classes) if classes.any?
    end

    if params[:mode].present?
      @mode = params[:mode]
      modes = @mode.upcase.split(/[^A-Z0-9]+/).reject(&:blank?)
      @all_spots = @all_spots.where("UPPER(mode) IN (?)", modes) if modes.any?
    end

    @all_spots = @all_spots.order('updated_at DESC').to_a


    @last_spot_seq_id = @all_spots.first.try(:id) || 0


    all_callsigns = (@all_spots.map(&:activatorCallsign) +
                                   @all_spots.flat_map(&:callsign) +
                                   @all_alerts.map(&:act_callsign)).compact.uniq

    User.preload_callsigns(all_callsigns)

    Asset.preload_codes(@all_spots.flat_map(&:code).compact.uniq)

  end

  def delete_alert
    alert = ConsolidatedAlert.find_by(id: params[:id])
    if current_user and (current_user.is_admin or current_user.is_web_admin or current_user.callsign == alert.activatingCallsign) then
      alert.destroy
      flash[:success] = "Alert #{params[:id]} deleted"
    else
      flash[:error] = "You do not have permissions to delete this alert"
    end
    alerts()
    redirect_to "/alerts"
  end

  def alerts
    daysago = 1
    daysago = params[:daysago].to_i if params[:daysago]
    @zone = "OC"
    @zone = params[:zone] if params[:zone]

    @all_alerts = ConsolidatedAlert.where("act_time > ? or (act_time + interval '1 hours' * duration::numeric) > ?", Time.now - daysago.days, Time.now - daysago.days)
    if @zone and @zone!='all' then
      @all_alerts = @all_alerts.where(continent: @zone)
    end

    if params[:class].present?
      @class = params[:class]
      classes = @class.upcase.split(/[^A-Z0-9]+/).reject(&:blank?)
      @all_alerts = @all_alerts.where("act_type && ARRAY[?]::varchar[]", classes) if classes.any?
    end


    @all_alerts = @all_alerts.order('act_time DESC')

    #preload user callsigns in one go
    User.preload_callsigns(@all_alerts.map(&:act_callsign)) # adjust column name if different

    Asset.preload_codes(@all_alerts.flat_map(&:code).compact.uniq)
  end
end

