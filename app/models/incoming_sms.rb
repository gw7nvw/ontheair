class IncomingSms < ApplicationRecord
    def self.duplicate?(from:, text:, sent_stamp:)
    # Fall back to a 5-minute time bucket only if the gateway omits sentStamp
    stamp_key = sent_stamp.presence || (Time.current.to_i / 300)
    payload = "#{from}|#{stamp_key}|#{text.to_s.strip}"

    digest = OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, payload)
    create!(digest: digest)
    false
  rescue ActiveRecord::RecordNotUnique
    true
  end
end
