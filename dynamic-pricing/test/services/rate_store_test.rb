require "test_helper"

class RateStoreTest < ActiveSupport::TestCase
  setup do
    @store = RateStore.new
  end

  test "fetch returns nil when store is empty" do
    assert_nil @store.fetch(period: "Summer", hotel: "FloatingPointResort", room: "SingletonRoom")
  end

  test "prefetch_all populates the store on successful response" do
    rates = RateStore::ALL_COMBINATIONS.map do |c|
      { "period" => c[:period], "hotel" => c[:hotel], "room" => c[:room], "rate" => "9999" }
    end
    mock_response = OpenStruct.new(success?: true, body: { "rates" => rates }.to_json)

    RateApiClient.stub(:get_all_rates, mock_response) do
      @store.prefetch_all
    end

    RateStore::ALL_COMBINATIONS.each do |c|
      assert_equal "9999", @store.fetch(period: c[:period], hotel: c[:hotel], room: c[:room]),
        "Expected rate for #{c.inspect} to be populated"
    end
  end

  test "prefetch_all does not update store on failed response" do
    success_rates = RateStore::ALL_COMBINATIONS.map do |c|
      { "period" => c[:period], "hotel" => c[:hotel], "room" => c[:room], "rate" => "1000" }
    end
    success_response = OpenStruct.new(success?: true, body: { "rates" => success_rates }.to_json)
    failure_response = OpenStruct.new(success?: false, body: "")

    RateApiClient.stub(:get_all_rates, success_response) { @store.prefetch_all }

    RateApiClient.stub(:get_all_rates, failure_response) { @store.prefetch_all }

    assert_equal "1000", @store.fetch(period: "Summer", hotel: "FloatingPointResort", room: "SingletonRoom")
  end

  test "ALL_COMBINATIONS contains all 36 valid combinations" do
    expected_count = Api::V1::PricingController::VALID_PERIODS.size *
                     Api::V1::PricingController::VALID_HOTELS.size *
                     Api::V1::PricingController::VALID_ROOMS.size
    assert_equal expected_count, RateStore::ALL_COMBINATIONS.size
  end

  test "ALL_COMBINATIONS covers every period, hotel, and room" do
    periods = RateStore::ALL_COMBINATIONS.map { |c| c[:period] }.uniq.sort
    hotels  = RateStore::ALL_COMBINATIONS.map { |c| c[:hotel] }.uniq.sort
    rooms   = RateStore::ALL_COMBINATIONS.map { |c| c[:room] }.uniq.sort

    assert_equal Api::V1::PricingController::VALID_PERIODS.sort, periods
    assert_equal Api::V1::PricingController::VALID_HOTELS.sort, hotels
    assert_equal Api::V1::PricingController::VALID_ROOMS.sort, rooms
  end

  test "start_refresh_loop returns a thread" do
    mock_response = OpenStruct.new(success?: false, body: "")
    RateApiClient.stub(:get_all_rates, mock_response) do
      thread = @store.start_refresh_loop
      assert_instance_of Thread, thread
      thread.kill
    end
  end
end
