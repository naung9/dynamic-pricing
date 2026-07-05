class RateApiClient
  include HTTParty
  base_uri ENV.fetch('RATE_API_URL', 'http://localhost:8080')
  headers "Content-Type" => "application/json"
  headers 'token' => ENV.fetch('RATE_API_TOKEN', '04aa6f42aa03f220c2ae9a276cd68c62')

  MAX_RETRIES = 3
  BASE_DELAY  = 1 # seconds

  def self.get_rate(period:, hotel:, room:)
    body = { attributes: [ { period: period, hotel: hotel, room: room } ] }.to_json
    with_retries { post("/pricing", body: body) }
  end

  def self.get_all_rates(combinations)
    body = { attributes: combinations.map { |c| { period: c[:period], hotel: c[:hotel], room: c[:room] } } }.to_json
    with_retries { post("/pricing", body: body) }
  end

  private_class_method def self.with_retries
    attempt = 0
    begin
      response = yield
      raise RetryableError if response.code >= 500 # 5xx codes are being retried due to the periodic api calls instead of being on demand
      response
    rescue RetryableError, SocketError, Errno::ECONNREFUSED, Net::OpenTimeout, Net::ReadTimeout => e
      attempt += 1
      raise e if attempt > MAX_RETRIES
      sleep(BASE_DELAY * (2 ** (attempt - 1)))
      retry
    end
  end

  RetryableError = Class.new(StandardError)
end
