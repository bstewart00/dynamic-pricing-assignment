Rails.application.routes.draw do
  namespace :api do
    namespace :v1 do
      get '/pricing', to: 'pricing#index'
      post '/clear_cache', to: 'pricing#clear_cache'
    end
  end
end
