# frozen_string_literal: true

TOKEN_EXPIRY = 3
# typed: false
module SessionsHelper
  def sign_in(user)
    remember_token = User.new_token
    Rails.logger.info "Assign RT: " + remember_token
    current_cookie_domain = if request.host.end_with?("ontheair.nz")
      ".ontheair.nz"
    elsif request.host.end_with?("parksnpeaks.org")
      ".parksnpeaks.org"
    else
      :all
    end
    if ENV["RAILS_ENV"] == "production"
      cookies[:remember_token2] = { value: remember_token, expires: TOKEN_EXPIRY.month.from_now.utc, domain: current_cookie_domain }
    else
      cookies[:remember_token3] = { value: remember_token, expires: TOKEN_EXPIRY.month.from_now.utc, domain: current_cookie_domain }
    end
    UserToken.create(remember_token: User.digest(remember_token), user_id: user.id)
    self.current_user = user
    session[:user_id] = user.id
    flush_old_tokens(user)
    request_ip = request.remote_ip

    user_agent = request.user_agent || "Unknown"
    UserAgent.where(user_ip: request_ip).update_all(
        access_count: 0,
        suspicious_access_count: 0,
        suspected_bot: false,
        confirmed_bot: false,
        confirmed_human: true,
        updated_at: Time.now
    )
  end

  def flush_old_tokens(user)
    uts=UserToken.where("user_id = #{user.id} and created_at < '#{TOKEN_EXPIRY.months.ago.strftime("%Y-%m-%d %H:%M")}'")
    uts.destroy_all
  end

  def sign_out
    @current_user_token.update_attribute(:remember_token,
                                  User.digest(User.new_token)) if @current_user_token
    if ENV["RAILS_ENV"] == "production"
      cookies.delete(:remember_token2, domain: "ontheair.nz")
    else
      cookies.delete(:remember_token3, domain: "ontheair.nz")

    end
    self.current_user = nil
    self.current_user_token = nil
    session[:user_id] = nil
  end

  def signed_in?
    !current_user.nil?
  end

  def write_access?
    (!current_user.nil? && !current_user.read_only)
  end

  def current_user=(user)
    @current_user = user
  end

  def current_user_token=(user_token)
    @current_user_token = user_token
  end

  def current_user
    return @current_user if defined?(@current_user)

    cookie_name = Rails.env.production? ? :remember_token2 : :remember_token3
    raw_token = cookies[cookie_name]
    return @current_user = nil if raw_token.blank?
  
    @current_user_token = UserToken.find_by(remember_token: User.digest(raw_token))
    @current_user = User.find_by(id: @current_user_token.user_id) if @current_user_token
  rescue StandardError
    cookies.delete(cookie_name)
    @current_user = nil
  end

  def current_timezone
    return @current_timezone if defined?(@current_timezone)

    @current_timezone =
      (Timezone.cached_by_id(current_user.timezone) if current_user&.timezone.present?) ||
      Timezone.cached_by_name("UTC")
  end

end
