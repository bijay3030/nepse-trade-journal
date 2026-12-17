module Api
  module V1
    # Settings → System health: is the data current, is the worker running, does Telegram
    # work (Maintenance::Health). catch_up runs the catch-up now instead of at the next hour.
    class SystemHealthController < BaseController
      def show
        render json: Maintenance::Health.call(user: current_user)
      end

      def catch_up
        CatchUpJob.perform_later
        render json: Maintenance::Health.call(user: current_user).merge(queued: true), status: :accepted
      end
    end
  end
end
