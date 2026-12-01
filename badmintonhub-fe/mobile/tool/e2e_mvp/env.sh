# Env for the Sprint 6 MVP walk-through (docs/backend/E2E.md has the long form). `source` me from badmintonhub-be/.
# A second stack on the same machine: E2E_DB, E2E_REDIS_DB, E2E_API_PORT, E2E_WEB_PORT (defaults = the walk-through's).
: "${E2E_DB:=bh_mvp}" "${E2E_REDIS_DB:=3}" "${E2E_API_PORT:=8110}" "${E2E_WEB_PORT:=8192}"
export E2E_DB E2E_REDIS_DB E2E_API_PORT E2E_WEB_PORT
export ENVIRONMENT=development OTP_DEBUG_ECHO=true EMAIL_SENDER=console EMAIL_DISPATCH=arq
export DATABASE_URL=postgresql+asyncpg://badminton:badminton@localhost:5435/$E2E_DB
export REDIS_URL=redis://localhost:6380/$E2E_REDIS_DB
export JWT_SECRET=e2e-jwt-secret-0123456789abcdef0123456789abcdef OTP_PEPPER=e2e-pepper
export LOGIN_METHODS=email,password,google,facebook EMAIL_MX_CHECK=false
export EMAIL_OTP_PER_IP_HOUR=1000 EMAIL_OTP_PER_DEVICE_HOUR=1000 EMAIL_DAILY_QUOTA=100000 EMAIL_CAPTCHA_IP_DISTINCT=1000
export CORS_ORIGINS=http://localhost:$E2E_WEB_PORT,http://127.0.0.1:$E2E_WEB_PORT${E2E_HOST:+,http://$E2E_HOST:$E2E_WEB_PORT}
