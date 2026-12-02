
require "sinatra"
require "pg"
require "bcrypt"
require "securerandom"
require "rack/utils"
require "json"
require "net/http"
require "uri"

set :bind, "0.0.0.0"
set :port, Integer(ENV.fetch("PORT", "4567"))

set :session_secret, ENV.fetch("SESSION_SECRET")

set :sessions, {
  key: "userhub.session",
  httponly: true,
  same_site: :lax,
  secure: ENV["RACK_ENV"] == "production"
}

enable :sessions

set :host_authorization, {
  permitted_hosts: [
    "ruby-userhub.dockhosting.cloud",
    "localhost",
    "127.0.0.1",
    "0.0.0.0"
  ]
}

# PostgreSQL database connection.
def database
  PG.connect(ENV.fetch("DATABASE_URL"))
end

# Create the users table when the application starts.
db = database

begin
  db.exec(<<~SQL)
    CREATE TABLE IF NOT EXISTS users (
      id BIGSERIAL PRIMARY KEY,
      name TEXT NOT NULL,
      email TEXT NOT NULL UNIQUE,
      password_hash TEXT NOT NULL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )
  SQL
ensure
  db.close
end

helpers do
  def require_api_login!
    unless current_user
      content_type :json
      halt 401, { error: "Authentication required" }.to_json
    end
  end

  def csrf_token
    session[:csrf_token] ||= SecureRandom.hex(32)
  end

  def h(value)
    Rack::Utils.escape_html(value.to_s)
  end

  def current_user
    return nil unless session[:user_id]

    db = database

    begin
      result = db.exec_params(
        "SELECT id, name, email, created_at FROM users WHERE id = $1",
        [session[:user_id]]
      )

      result.first
    ensure
      db.close
    end
  end

  def require_login!
    return if current_user

    session[:error] = "Please log in to continue."
    redirect "/login"
  end

  def set_flash(type, message)
    session[type] = message
  end
end

before do
  if request.post?
    expected_token = session[:csrf_token]
    submitted_token = params[:csrf_token].to_s

    tokens_match =
      expected_token &&
      !submitted_token.empty? &&
      expected_token.bytesize == submitted_token.bytesize &&
      Rack::Utils.secure_compare(
        expected_token,
        submitted_token
      )

    warn "[CSRF DEBUG] method=#{request.request_method}"
    warn "[CSRF DEBUG] session_token_present=#{!expected_token.nil?}"
    warn "[CSRF DEBUG] submitted_token_present=#{!submitted_token.empty?}"
    warn "[CSRF DEBUG] tokens_match=#{!!tokens_match}"

    unless tokens_match
      halt 403, "Invalid or missing CSRF token. Please refresh the page and try again."
    end
  end

  @current_user = current_user
  @error = session.delete(:error)
  @success = session.delete(:success)
end

get "/" do
  redirect @current_user ? "/dashboard" : "/register"
end

get "/register" do
  redirect "/dashboard" if @current_user
  erb :register
end

post "/register" do
  name = params[:name].to_s.strip
  email = params[:email].to_s.strip.downcase
  password = params[:password].to_s

  if name.empty? || email.empty? || password.empty?
    @error = "All fields are required."
    return erb :register
  end

  unless email.match?(/\A[^@\s]+@[^@\s]+\.[^@\s]+\z/)
    @error = "Please enter a valid email address."
    return erb :register
  end

  if password.length < 8
    @error = "Password must contain at least 8 characters."
    return erb :register
  end

  password_hash = BCrypt::Password.create(password)

  db = nil

  begin
    db = database

    result = db.exec_params(
      "INSERT INTO users (name, email, password_hash)
       VALUES ($1, $2, $3)
       RETURNING id",
      [name, email, password_hash.to_s]
    )

    user_id = result.first["id"].to_i

    session.clear
    session[:user_id] = user_id

    redirect "/dashboard"

  rescue PG::UniqueViolation
    @error = "An account with this email already exists."
    erb :register

  ensure
    db&.close unless db&.finished?
  end
end

get "/login" do
  redirect "/dashboard" if @current_user
  erb :login
end

post "/login" do
  email = params[:email].to_s.strip.downcase
  password = params[:password].to_s

  db = database

  begin
    result = db.exec_params(
      "SELECT id, name, email, password_hash
       FROM users
       WHERE email = $1",
      [email]
    )

    user = result.first
  ensure
    db.close
  end

  if user && BCrypt::Password.new(user["password_hash"]) == password
    session.clear
    session[:user_id] = user["id"].to_i
    redirect "/dashboard"
  else
    @error = "Invalid email or password."
    erb :login
  end
end

get "/dashboard" do
  require_login!
  @current_user = current_user

  db = database

  begin
    result = db.exec("SELECT COUNT(*) AS count FROM users")
    @user_count = result.first["count"].to_i
  ensure
    db.close
  end

  erb :dashboard
end

post "/logout" do
  session.clear
  redirect "/login"
end

# API: Get aggregate user statistics.
get "/api/users/stats" do
  require_api_login!
  content_type :json

  db = database

  begin
    total_users = db.exec(
      "SELECT COUNT(*) AS count FROM users"
    ).first["count"].to_i

    gmail_users = db.exec_params(
      "SELECT COUNT(*) AS count FROM users
       WHERE LOWER(email) LIKE $1",
      ["%@gmail.com"]
    ).first["count"].to_i

    {
      total_users: total_users,
      gmail_users: gmail_users
    }.to_json
  ensure
    db.close
  end
end

# API: Get the most recently registered users.
get "/api/users/recent" do
  require_api_login!
  content_type :json

  limit = params.fetch("limit", "5").to_i
  limit = [[limit, 1].max, 20].min

  db = database

  begin
    result = db.exec_params(
      "SELECT id, name, email, created_at
       FROM users
       ORDER BY created_at DESC, id DESC
       LIMIT $1",
      [limit]
    )

    users = result.to_a

    {
      count: users.length,
      users: users.map do |user|
        {
          id: user["id"].to_i,
          name: user["name"],
          email: user["email"],
          created_at: user["created_at"]
        }
      end
    }.to_json
  ensure
    db.close
  end
end

# API: Search users by email domain.
get "/api/users/by-domain" do
  require_api_login!
  content_type :json

  domain = params["domain"].to_s.downcase.strip

  unless domain.match?(/\A[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?\.[a-z]{2,}\z/)
    halt 400, { error: "Please provide a valid email domain." }.to_json
  end

  db = database

  begin
    result = db.exec_params(
      "SELECT id, name, email, created_at
       FROM users
       WHERE LOWER(email) LIKE $1
       ORDER BY id DESC",
      ["%@#{domain}"]
    )

    users = result.to_a

    {
      domain: domain,
      count: users.length,
      users: users.map do |user|
        {
          id: user["id"].to_i,
          name: user["name"],
          email: user["email"],
          created_at: user["created_at"]
        }
      end
    }.to_json
  ensure
    db.close
  end
end

# AI-powered natural-language questions about registered users.
get "/assistant" do
  require_login!

  @question = nil
  @answer = nil
  @users = []

  erb :assistant
end

post "/assistant" do
  require_login!

  @question = params[:question].to_s.strip
  @answer = nil
  @users = []

  if @question.empty?
    @answer = "Please enter a question."
    return erb :assistant
  end

  if @question.length > 500
    @answer = "Please keep your question under 500 characters."
    return erb :assistant
  end

  
begin
  api_key = ENV["GEMINI_API_KEY"].to_s.strip

  raise "GEMINI_API_KEY is missing" if api_key.empty?

  model = ENV.fetch("GEMINI_MODEL", "gemini-3.5-flash-lite")

  uri = URI(
    "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent"
  )

  system_prompt = <<~PROMPT
    Classify the user's question about a user registration database.

    Return ONLY one JSON object with these keys:
    intent, limit, domain.

    Allowed intents:
    user_stats, recent_users, users_by_domain, unknown.

    Use user_stats for total registered users or Gmail counts.
    Use recent_users for recently registered users.
    Use users_by_domain for users whose email ends with a domain.

    For recent_users, set limit to the requested number, default 5.
    For users_by_domain, set domain to the requested email domain.
    Otherwise use unknown.

    Never return SQL or extra text.

    Example:
    {"intent":"recent_users","limit":5,"domain":""}
  PROMPT

  request = Net::HTTP::Post.new(uri)
  request["Content-Type"] = "application/json"
  request["x-goog-api-key"] = api_key

  request.body = {
    "systemInstruction" => {
      "parts" => [
        { "text" => system_prompt }
      ]
    },
    "contents" => [
      {
        "role" => "user",
        "parts" => [
          { "text" => @question }
        ]
      }
    ],
    "generationConfig" => {
      "temperature" => 0,
      "maxOutputTokens" => 150,
      "responseMimeType" => "application/json"
    }
  }.to_json

  response = Net::HTTP.start(
    uri.hostname,
    uri.port,
    use_ssl: true,
    open_timeout: 10,
    read_timeout: 60
  ) do |http|
    http.request(request)
  end

  unless response.is_a?(Net::HTTPSuccess)
    raise "Gemini API error (HTTP #{response.code}): #{response.body}"
  end

  response_json = JSON.parse(response.body)

  raw = response_json
    .dig("candidates", 0, "content", "parts")
    &.filter_map { |part| part["text"] }
    &.join

  raise "Empty Gemini response" if raw.to_s.strip.empty?

  decision = JSON.parse(raw)
  intent = decision["intent"]

  unless %w[user_stats recent_users users_by_domain unknown].include?(intent)
    raise "Invalid assistant intent"
  end


    case intent
    when "user_stats"
      db = database

      begin
        total = db.exec(
          "SELECT COUNT(*) AS count FROM users"
        ).first["count"].to_i

        gmail = db.exec_params(
          "SELECT COUNT(*) AS count FROM users
           WHERE LOWER(email) LIKE $1",
          ["%@gmail.com"]
        ).first["count"].to_i

        @answer = "There are #{total} registered users. #{gmail} have Gmail addresses."
      ensure
        db.close
      end

    when "recent_users"
      limit = decision["limit"].to_i
      limit = 5 if limit <= 0
      limit = [[limit, 1].max, 20].min

      db = database

      begin
        result = db.exec_params(
          "SELECT name, email, created_at
           FROM users
           ORDER BY created_at DESC, id DESC
           LIMIT $1",
          [limit]
        )

        @users = result.to_a
        @answer = "Here are #{@users.length} most recently registered users."
      ensure
        db.close
      end

    when "users_by_domain"
      domain = decision["domain"].to_s.downcase.strip

      unless domain.match?(/\A[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?\.[a-z]{2,}\z/)
        @answer = "Please ask about a valid email domain, such as gmail.com."
        return erb :assistant
      end

      db = database

      begin
        result = db.exec_params(
          "SELECT name, email, created_at
           FROM users
           WHERE LOWER(email) LIKE $1
           ORDER BY id DESC",
          ["%@#{domain}"]
        )

        @users = result.to_a
        @answer = "Found #{@users.length} users with email addresses at #{domain}."
      ensure
        db.close
      end

    else
      @answer = "I can answer questions about total users, Gmail addresses, recent registrations, and email domains. Try: How many users are registered?"
    end

rescue StandardError => e
    warn "Assistant error: #{e.class}: #{e.message}"
    @answer = "Sorry, the AI assistant is temporarily unavailable. Please try again."
end

  erb :assistant
end

not_found do
  "Page not found"
end
