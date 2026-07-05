module Api::V1
  class PricingService < BaseService
    def initialize(period:, hotel:, room:)
      @period = period
      @hotel = hotel
      @room = room
    end

    def run
      rate = Rails.application.config.rate_store.fetch(period: @period, hotel: @hotel, room: @room)
      if rate
        @result = rate
      else
        errors << "Rate unavailable, please try again shortly"
      end
    end
  end
end
