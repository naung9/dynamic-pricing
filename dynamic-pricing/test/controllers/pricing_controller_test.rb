require "test_helper"

class Api::V1::PricingControllerTest < ActionDispatch::IntegrationTest
  setup do
    @rate_store = RateStore.new
  end

  test "should get pricing with all parameters" do
    @rate_store.stub(:fetch, "15000") do
      Rails.application.config.stub(:rate_store, @rate_store) do
        get api_v1_pricing_url, params: {
          period: "Summer",
          hotel: "FloatingPointResort",
          room: "SingletonRoom"
        }

        assert_response :success
        assert_equal "application/json", @response.media_type

        json_response = JSON.parse(@response.body)
        assert_equal "15000", json_response["rate"]
      end
    end
  end

  test "should return error when rate store has no rate" do
    @rate_store.stub(:fetch, nil) do
      Rails.application.config.stub(:rate_store, @rate_store) do
        get api_v1_pricing_url, params: {
          period: "Summer",
          hotel: "FloatingPointResort",
          room: "SingletonRoom"
        }

        assert_response :bad_request
        assert_equal "application/json", @response.media_type

        json_response = JSON.parse(@response.body)
        assert_includes json_response["error"], "Rate unavailable"
      end
    end
  end

  test "should return error without any parameters" do
    get api_v1_pricing_url

    assert_response :bad_request
    assert_equal "application/json", @response.media_type

    json_response = JSON.parse(@response.body)
    assert_includes json_response["error"], "Missing required parameters"
  end

  test "should handle empty parameters" do
    get api_v1_pricing_url, params: {
      period: "",
      hotel: "",
      room: ""
    }

    assert_response :bad_request
    assert_equal "application/json", @response.media_type

    json_response = JSON.parse(@response.body)
    assert_includes json_response["error"], "Missing required parameters"
  end

  test "should reject invalid period" do
    get api_v1_pricing_url, params: {
      period: "summer-2024",
      hotel: "FloatingPointResort",
      room: "SingletonRoom"
    }

    assert_response :bad_request
    assert_equal "application/json", @response.media_type

    json_response = JSON.parse(@response.body)
    assert_includes json_response["error"], "Invalid period"
  end

  test "should reject invalid hotel" do
    get api_v1_pricing_url, params: {
      period: "Summer",
      hotel: "InvalidHotel",
      room: "SingletonRoom"
    }

    assert_response :bad_request
    assert_equal "application/json", @response.media_type

    json_response = JSON.parse(@response.body)
    assert_includes json_response["error"], "Invalid hotel"
  end

  test "should reject invalid room" do
    get api_v1_pricing_url, params: {
      period: "Summer",
      hotel: "FloatingPointResort",
      room: "InvalidRoom"
    }

    assert_response :bad_request
    assert_equal "application/json", @response.media_type

    json_response = JSON.parse(@response.body)
    assert_includes json_response["error"], "Invalid room"
  end
end
