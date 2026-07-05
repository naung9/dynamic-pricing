require "test_helper"

class RateApiClientTest < ActiveSupport::TestCase
  SUCCESS_RESPONSE = OpenStruct.new(code: 200, success?: true, body: { "rates" => [] }.to_json)
  ERROR_5XX        = OpenStruct.new(code: 503, success?: false)
  ERROR_4XX        = OpenStruct.new(code: 422, success?: false)

  # --- get_rate ---

  test "get_rate returns response on success" do
    RateApiClient.stub(:post, SUCCESS_RESPONSE) do
      result = RateApiClient.get_rate(period: "Summer", hotel: "FloatingPointResort", room: "SingletonRoom")
      assert_equal SUCCESS_RESPONSE, result
    end
  end

  test "get_rate does not retry on 4xx" do
    call_count = 0
    RateApiClient.stub(:post, ->(*) { call_count += 1; ERROR_4XX }) do
      RateApiClient.get_rate(period: "Summer", hotel: "FloatingPointResort", room: "SingletonRoom")
    end
    assert_equal 1, call_count
  end

  # --- get_all_rates ---

  test "get_all_rates sends all combinations in a single request" do
    combinations = [
      { period: "Summer", hotel: "FloatingPointResort", room: "SingletonRoom" },
      { period: "Winter", hotel: "GitawayHotel",        room: "BooleanTwin" }
    ]
    expected_body = {
      attributes: [
        { period: "Summer", hotel: "FloatingPointResort", room: "SingletonRoom" },
        { period: "Winter", hotel: "GitawayHotel",        room: "BooleanTwin" }
      ]
    }.to_json

    RateApiClient.stub(:post, ->(path, opts) {
      assert_equal "/pricing", path
      assert_equal expected_body, opts[:body]
      SUCCESS_RESPONSE
    }) do
      RateApiClient.get_all_rates(combinations)
    end
  end

  # --- retry on 5xx ---

  test "retries up to MAX_RETRIES times on 5xx then raises" do
    call_count = 0
    RateApiClient.stub(:post, ->(*) { call_count += 1; ERROR_5XX }) do
      RateApiClient.stub(:sleep, nil) do
        assert_raises(RateApiClient::RetryableError) do
          RateApiClient.get_all_rates(RateStore::ALL_COMBINATIONS)
        end
      end
    end
    assert_equal RateApiClient::MAX_RETRIES + 1, call_count
  end

  test "succeeds after a transient 5xx on the first attempt" do
    call_count = 0
    RateApiClient.stub(:post, ->(*) { call_count += 1; call_count == 1 ? ERROR_5XX : SUCCESS_RESPONSE }) do
      RateApiClient.stub(:sleep, nil) do
        result = RateApiClient.get_all_rates(RateStore::ALL_COMBINATIONS)
        assert_equal SUCCESS_RESPONSE, result
      end
    end
    assert_equal 2, call_count
  end

  # --- retry on network errors ---

  [SocketError, Errno::ECONNREFUSED, Net::OpenTimeout, Net::ReadTimeout].each do |error_class|
    test "retries and raises on #{error_class}" do
      call_count = 0
      RateApiClient.stub(:post, ->(*) { call_count += 1; raise error_class }) do
        RateApiClient.stub(:sleep, nil) do
          assert_raises(error_class) do
            RateApiClient.get_all_rates(RateStore::ALL_COMBINATIONS)
          end
        end
      end
      assert_equal RateApiClient::MAX_RETRIES + 1, call_count
    end

    test "succeeds after transient #{error_class}" do
      call_count = 0
      RateApiClient.stub(:post, ->(*) { call_count += 1; call_count == 1 ? raise(error_class) : SUCCESS_RESPONSE }) do
        RateApiClient.stub(:sleep, nil) do
          result = RateApiClient.get_all_rates(RateStore::ALL_COMBINATIONS)
          assert_equal SUCCESS_RESPONSE, result
        end
      end
      assert_equal 2, call_count
    end
  end

  # --- exponential backoff ---

  test "sleeps with exponential backoff between retries" do
    sleep_durations = []
    RateApiClient.stub(:post, ->(*) { ERROR_5XX }) do
      RateApiClient.stub(:sleep, ->(n) { sleep_durations << n }) do
        assert_raises(RateApiClient::RetryableError) do
          RateApiClient.get_all_rates(RateStore::ALL_COMBINATIONS)
        end
      end
    end
    assert_equal [1, 2, 4], sleep_durations
  end
end
