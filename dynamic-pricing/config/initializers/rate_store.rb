# Fetch all rates at startup and refresh them periodically
Rails.application.config.after_initialize do
  Rails.application.config.rate_store = RateStore.new
  Rails.application.config.rate_store.prefetch_all
  Rails.application.config.rate_store.start_refresh_loop
end
