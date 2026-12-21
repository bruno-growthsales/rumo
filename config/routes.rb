Rails.application.routes.draw do
  # Em desenvolvimento, redireciona 127.0.0.1 para localhost, para usar o mesmo host do
  # servidor do Vite. Só lá: em produção o healthcheck (curl 127.0.0.1/up) levaria 301.
  if Rails.env.development?
    constraints(host: "127.0.0.1") do
      get "(*path)", to: redirect { |_params, req| "#{req.protocol}localhost:#{req.port}#{req.fullpath}" }
    end
  end

  resource :session, only: %i[new create destroy]
  resources :passwords, param: :token, only: %i[new create edit update]
  resource :registration, only: %i[new create], path: "cadastro"

  resource :profile, only: :update do
    resource :avatar, only: %i[update destroy], module: :profiles
  end
  resources :avatars, only: :show
  resource :notification_preferences, only: :update
  resources :notification_reads, only: :create
  resource :search, only: :show
  resource :smtp_setting, only: %i[update destroy] do
    post :test
  end
  resource :ai_setting, only: %i[update destroy] do
    post :test
    delete :key, action: :remove_key
  end
  resources :invitations, only: [] do
    member do
      post :accept
      post :decline
    end
  end

  resources :projects, only: %i[new create] do
    resources :cards, only: :create do
      post :reorder, on: :collection
      # Aviso de card repetido enquanto se digita o título (JSON).
      get :similar, on: :collection
    end
    resources :memberships, only: %i[create update destroy] do
      post :activate, on: :member
    end
    resource :own_membership, only: %i[update destroy], path: "membership"
    resources :areas, only: %i[create update destroy]
    resource :import, only: :create do
      get :template
      # Prévia com o mapeamento das colunas (JSON); nada é gravado.
      post :preview
    end
    resource :activity_export, only: :show, path: "historico.json"
  end
  patch "projects/:id", to: "projects#update"
  delete "projects/:id", to: "projects#destroy"
  # "Todos os projetos": as mesmas telas, juntando os projetos de quem está logado. Vem antes de :id.
  get "projects/todos(/:view)", to: "projects#index", as: :all_projects, constraints: { view: /quadro|decidir|fazer|medir|bi|equipe|cronograma/ }
  get "projects/:id(/:view)", to: "projects#show", as: :project, constraints: { view: /quadro|decidir|fazer|medir|bi|equipe|cronograma/ }
  get "projects/:project_id/configuracoes(/:tab)", to: "settings#show", as: :settings

  resources :cards, only: :update do
    member do
      post :move
      patch :dates
      post :cancel
      post :reopen
      # Caixinha da subtarefa (finaliza ou volta) e ordem das subtarefas irmãs.
      post :check
      post :reorder_children
    end
    resources :solutions, only: :create do
      post :reorder, on: :collection
    end
    # 5 Porquês: a cadeia até a causa raiz.
    resources :whys, only: :create
    resources :comments, only: :create
    resources :status_updates, only: :create
    # Cronômetro e horas lançadas no card.
    resource :timer, only: :create
    resources :time_entries, only: :create
    resources :links, only: :create, controller: :card_links
  end
  resources :comments, only: :destroy
  resources :whys, only: %i[update destroy] do
    post :root, on: :member
  end
  resource :timer, only: :destroy
  resources :time_entries, only: %i[update destroy]
  resources :card_links, only: :destroy
  resources :solutions, only: %i[update destroy] do
    member do
      post :use
      post :restore
    end
  end

  # Metas da empresa (acima dos projetos). As rotas mais específicas vêm antes de /metas/:id.
  resources :pillars, path: "metas/pilares", only: %i[create update destroy]
  resources :metrics, path: "metas/metricas", only: %i[index create update destroy] do
    resources :readings, only: :create, controller: :metric_readings, path: "leituras"
  end
  resources :card_metrics, path: "metas/iniciativas", only: %i[create destroy]
  scope "metas/propostas", controller: :proposals, as: :proposals do
    post "aceitar", action: :accept, as: :accept
    post "descartar", action: :discard, as: :discard
    post "desfazer", action: :undo, as: :undo
  end
  resources :objectives, path: "metas", only: %i[index show create update destroy]

  # Leituras de métricas por integração (token pessoal, o mesmo do MCP)
  namespace :api do
    post "metrics/:metric_id/readings", to: "metric_readings#create", as: :metric_readings
  end

  # MCP para assistentes de IA (token pessoal em Configurações › Perfil)
  match "mcp", to: "mcp#create", via: %i[get post delete]
  resources :api_tokens, only: %i[create destroy]

  # PWA: instalar no celular
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  get "up" => "rails/health#show", as: :rails_health_check
  root "home#show"
end
