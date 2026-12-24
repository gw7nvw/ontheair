# frozen_string_literal: true

# typed: true

class Scorer
  @queue = :ontheair

  def self.perform
    Process.setpriority(Process::PRIO_PROCESS, 0, 19) rescue nil

    puts "SCORER: Got called"
    u = User.transaction do
      candidate = User.where(outstanding: true).lock("FOR UPDATE SKIP LOCKED").first
      if candidate
        candidate.update_column(:outstanding, false)
        candidate
      end
    end
    return unless u

    puts "SCORER: Got user " + u.callsign
    u.update_score
    sleep 0.05
    u.check_awards
    sleep 0.05
    u.check_completion_awards("region")
    sleep 0.05
    u.check_completion_awards("district")
    sleep 0.5
  end
end
