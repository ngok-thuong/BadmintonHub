# Env for the Sprint 6 MVP walk-through (docs/backend/E2E.md has the long form). `source` me from badmintonhub-be/.
export ENVIRONMENT=development OTP_DEBUG_ECHO=true EMAIL_SENDER=console EMAIL_DISPATCH=arq
export DATABASE_URL=postgresql+asyncpg://badminton:badminton@localhost:5435/bh_mvp
export REDIS_URL=redis://localhost:6380/3
export JWT_SECRET=e2e-jwt-secret-0123456789abcdef0123456789abcdef OTP_PEPPER=e2e-pepper
export LOGIN_METHODS=email,password,google,facebook EMAIL_MX_CHECK=false
export EMAIL_OTP_PER_IP_HOUR=1000 EMAIL_OTP_PER_DEVICE_HOUR=1000 EMAIL_DAILY_QUOTA=100000 EMAIL_CAPTCHA_IP_DISTINCT=1000
export CORS_ORIGINS=http://localhost:8192,http://127.0.0.1:8192
