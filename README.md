# UserHub

UserHub is a Ruby web application built with Sinatra and PostgreSQL. It provides user registration, authentication, account management, API endpoints for querying user data, and an AI-powered natural-language assistant.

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

### AI-Powered Natural-Language Assistant
- Accepts natural-language questions about registered users.
- Uses Google's Gemini API to classify questions into supported query types.
- Retrieves actual information from PostgreSQL through predefined, parameterized queries.
- Supports questions about total users, Gmail addresses, recent registrations, and email domains.
- Uses the `gemini-3.5-flash-lite` model by default.
- Does not allow the language model to generate or execute SQL queries.

The assistant uses the Google Gemini API. The API key must be configured through the `GEMINI_API_KEY` environment variable.

## Tech Stack

- **Ruby** — Application programming language
- **Sinatra** — Web framework
- **PostgreSQL** — Relational database
- **Neon** — Managed PostgreSQL hosting
- **Google Gemini API** — Natural-language question classification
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
- A Google Gemini API key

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

The application requires a PostgreSQL connection URL, a secure session secret, and a Google Gemini API key.

Set the following environment variables before starting the application:

```bash
export DATABASE_URL="your_postgresql_connection_string"
export SESSION_SECRET="$(ruby -rsecurerandom -e 'puts SecureRandom.hex(64)')"
export GEMINI_MODEL="gemini-3.5-flash-lite"
```

To enter your Gemini API key without putting its value directly into your shell command history:

```bash
read -s GEMINI_API_KEY
export GEMINI_API_KEY
```

Paste your API key when prompted and press Enter.

You can obtain a Gemini API key from [Google AI Studio](https://aistudio.google.com/api-keys).

`GEMINI_MODEL` is optional because the application uses `gemini-3.5-flash-lite` as its default model.

Keep all credentials private. Never commit API keys, database credentials, or session secrets to the repository.

### 4. Start the application

```bash
bundle exec ruby app.rb
```

### 5. Open the application

Visit:

- Registration: http://127.0.0.1:4567/register
- Login: http://127.0.0.1:4567/login
- Dashboard: http://127.0.0.1:4567/dashboard
- Assistant: http://127.0.0.1:4567/assistant

The `users` table is created automatically when the application starts if it does not already exist.

## Deployment

UserHub can be deployed on a hosting platform with support for Ruby applications.

Configure the following environment variables in the hosting platform:

| Variable | Description |
|---|---|
| `DATABASE_URL` | PostgreSQL connection string from Neon |
| `SESSION_SECRET` | Secure random secret used to sign session cookies |
| `GEMINI_API_KEY` | API key obtained from Google AI Studio |
| `GEMINI_MODEL` | Gemini model name; defaults to `gemini-3.5-flash-lite` |
| `RACK_ENV` | Set to `production` |
| `PORT` | Provided by the hosting platform when applicable |

Do not hardcode secrets or database credentials in the application source code.

The application binds to `0.0.0.0` and uses the hosting platform's `PORT` environment variable.

### Gemini API Usage

The assistant uses Google's Gemini API. The `gemini-3.5-flash-lite` model is configured by default.

The application can use the Gemini API Free Tier, subject to Google's current availability, usage limits, and terms. Check the current quotas and pricing in Google AI Studio before relying on the service.

The API key must be configured as a hosting environment variable. It must never be exposed in source code or committed to Git.

## Security

- Passwords are stored as BCrypt hashes rather than plaintext.
- SQL queries use parameterized statements.
- Dashboard and API access require authentication.
- POST requests are validated using CSRF tokens.
- Session cookies use HTTP-only and `SameSite=Lax` settings.
- Secure session cookies are enabled in the production environment.
- Database credentials, session secrets, and API keys are provided through environment variables.
- The language model classifies user questions; database queries are predefined by the application.

Additional production security hardening, monitoring, and testing may be required before broader public use.

## Project Roadmap

- [x] User registration and authentication
- [x] Private user dashboard
- [x] Basic CSRF protection
- [x] API endpoints for querying user data
- [x] Natural-language questions and AI-generated answers based on database results
- [x] PostgreSQL database integration
- [x] Google Gemini API integration
- [ ] AI-powered application controls (optional)

## Author

[Maryam Khodaparast](https://github.com/marykhodaparast)