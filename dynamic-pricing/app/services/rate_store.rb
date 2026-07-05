class RateStore
  REFRESH_INTERVAL = 305 # 5 minutes and 5 seconds.

  ALL_COMBINATIONS = Api::V1::PricingController::VALID_PERIODS.flat_map do |period|
    Api::V1::PricingController::VALID_HOTELS.flat_map do |hotel|
      Api::V1::PricingController::VALID_ROOMS.map do |room|
        { period: period, hotel: hotel, room: room }
      end
    end
  end.freeze

  def initialize
    @store = {}
    @mutex = Mutex.new
  end

  def fetch(period:, hotel:, room:)
    @mutex.synchronize { @store[[period, hotel, room]] }
  end

  # This code is created as POC. Actual productions should use cache servers like REDIS or VALKEY.
  # Fetch all possible combinations of periods, hotels, rooms at once and save them in memory
  def prefetch_all
    response = RateApiClient.get_all_rates(ALL_COMBINATIONS)
    return unless response.success?

    parsed = JSON.parse(response.body)
    new_store = {}
    parsed["rates"].each do |r|
      new_store[[r["period"], r["hotel"], r["room"]]] = r["rate"]
    end

    @mutex.synchronize { @store = new_store }
  end

  # This code is created as POC. Actual productions should use production grade scheduler libraries 
  def start_refresh_loop
    Thread.new do
      loop do
        sleep REFRESH_INTERVAL
        prefetch_all
      end
    end
  end
end
