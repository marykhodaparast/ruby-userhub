# UserHub

UserHub is a Ruby web application built with Sinatra and PostgreSQL. It provides user registration, authentication, account management, API endpoints for querying user data, and a natural-language assistant for database questions.

## Features

### User Authentication
- User registration with name, email, and password
- Secure password hashing using BCrypt
- Login and logout functionality
- Duplicate email prevention
- Case-insensitive email handling through application-level normalization
- Session-based authentication
- Private dashboard for authenticated users
- CSRF token validation for POST requests

### Dashboard
- Personalized welcome message
- Total registered user count
- Display of the authenticated user's email address
- Responsive interface for desktop and mobile devices

### User Data API
Authenticated API endpoints for retrieving user information:

- `GET /api/users/stats` — Returns total registered users and Gmail account counts.
- `GET /api/users/recent` — Returns the most recently registered users. Accepts an optional `limit` parameter.
- `GET /api/users/by-domain` — Finds users by email domain. Requires a `domain` parameter.

API requests require an authenticated session.

### Natural-Language Assistant
- Accepts natural-language questions about registered users.
- Uses a language model to classify questions into supported query types.
- Retrieves actual information from PostgreSQL through predefined, parameterized queries.
- Supports questions about total users, Gmail addresses, recent registrations, and email domains.
- Does not allow the language model to generate or execute SQL queries.

**Note:** The assistant currently expects a locally running model that provides an OpenAI-compatible API at `http://127.0.0.1:8080/v1/chat/completions`. This service must be available separately for the assistant to work.

## Tech Stack

- **Ruby** — Application programming language
- **Sinatra** — Web framework
- **PostgreSQL** — Relational database
- **Neon** — Managed PostgreSQL hosting
- **pg** — PostgreSQL adapter for Ruby
- **BCrypt** — Password hashing
- **ERB** — Server-rendered HTML templates
- **Rack / Rackup / Puma** — Application server tooling
- **HTML and CSS** — User interface

## Requirements

- Ruby
- Bundler
- Git
- A PostgreSQL database
- A valid database connection URL

## Getting Started

### 1. Clone the repository

```bash
git clone https://github.com/marykhodaparast/ruby-userhub.git
cd ruby-userhub
```

### 2. Install dependencies

```bash
bundle install
```

### 3. Configure environment variables

The application requires a PostgreSQL connection URL and a secure session secret.

Set the following environment variables before starting the application:

```bash
export DATABASE_URL="your_postgresql_connection_string"
export SESSION_SECRET="$(ruby -rsecurerandom -e 'puts SecureRandom.hex(64)')"
export RACK_ENV="development"
```

Keep these values private. Never commit database credentials or session secrets to the repository.

### 4. Start the application

```bash
bundle exec rackup config.ru -p 9292
```

### 5. Open the application

Visit:

- Registration: http://127.0.0.1:9292/register
- Login: http://127.0.0.1:9292/login
- Dashboard: http://127.0.0.1:9292/dashboard
- Assistant: http://127.0.0.1:9292/assistant

The `users` table is created automatically when the application starts if it does not already exist.

## Deployment

UserHub can be deployed on a hosting platform with support for Ruby applications.

The production environment requires these environment variables:

| Variable | Description |
|---|---|
| `DATABASE_URL` | PostgreSQL connection string from Neon |
| `SESSION_SECRET` | Secure random secret used to sign session cookies |
| `RACK_ENV` | Set to `production` |
| `PORT` | Provided by the hosting platform when applicable |

Do not hardcode secrets or database credentials in the application source code.

The application binds to `0.0.0.0` and uses the hosting platform's `PORT` environment variable.

**Deployment note:** The natural-language assistant requires a separately hosted or otherwise accessible language-model service. Its current local endpoint is not automatically available in a production hosting environment.

## Security

- Passwords are stored as BCrypt hashes rather than plaintext.
- SQL queries use parameterized statements.
- Dashboard and API access require authentication.
- POST requests are validated using CSRF tokens.
- Session cookies use HTTP-only and `SameSite=Lax` settings.
- Secure session cookies are enabled in the production environment.
- Database credentials and session secrets are provided through environment variables.
- The language model classifies user questions; database queries are predefined by the application.

Additional production security hardening, monitoring, and testing may be required before broader public use.

## Project Roadmap

- [x] User registration and authentication
- [x] Private user dashboard
- [x] Basic CSRF protection
- [x] API endpoints for querying user data
- [x] Natural-language questions and AI-generated answers based on database results
- [x] PostgreSQL database integration
- [ ] Production deployment of the language-model service
- [ ] AI-powered application controls (optional)

## Author

[Maryam Khodaparast](https://github.com/marykhodaparast)