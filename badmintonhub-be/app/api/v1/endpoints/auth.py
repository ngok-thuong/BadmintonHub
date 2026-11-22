from typing import Annotated

from fastapi import APIRouter, Depends, Request, Response, status

from app.core.deps import CurrentAuth, DbSession, client_meta, get_current_auth
from app.core.errors import AppError
from app.schemas.auth import (
    AuthResponse,
    LoginRequest,
    RefreshRequest,
    RegisterRequest,
    SocialLoginRequest,
    UserOut,
)
from app.services.auth import AuthService, user_out
from app.services.social import SocialVerifier, get_social_verifiers

router = APIRouter(prefix="/auth", tags=["auth"])


def _service(db: DbSession, request: Request) -> AuthService:
    ip, ua = client_meta(request)
    return AuthService(db, ip=ip, user_agent=ua)


Svc = Annotated[AuthService, Depends(_service)]
Current = Annotated[CurrentAuth, Depends(get_current_auth)]


@router.post("/register", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
async def register(body: RegisterRequest, svc: Svc, db: DbSession) -> AuthResponse:
    res = await svc.register(body.email, body.password, body.full_name)
    await db.commit()
    return res


@router.post("/login", response_model=AuthResponse)
async def login(body: LoginRequest, svc: Svc, db: DbSession) -> AuthResponse:
    res = await svc.login(body.email, body.password)
    await db.commit()
    return res


@router.post("/social", response_model=AuthResponse)
async def social(
    body: SocialLoginRequest,
    svc: Svc,
    db: DbSession,
    verifiers: Annotated[dict[str, SocialVerifier], Depends(get_social_verifiers)],
) -> AuthResponse:
    verifier = verifiers.get(body.provider)
    if verifier is None:
        raise AppError(422, "PROVIDER_UNSUPPORTED", "Nhà cung cấp không được hỗ trợ.")
    profile = await verifier.verify(body.token, body.nonce)
    res = await svc.social_login(profile)
    await db.commit()
    return res


@router.post("/refresh", response_model=AuthResponse)
async def refresh(body: RefreshRequest, svc: Svc, db: DbSession) -> AuthResponse:
    try:
        res = await svc.refresh(body.refresh_token)
    except AppError:
        await db.commit()  # persists revocation on token reuse
        raise
    await db.commit()
    return res


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT)
async def logout(auth: Current, svc: Svc, db: DbSession) -> Response:
    await svc.logout(auth.session_id)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/logout-all", status_code=status.HTTP_204_NO_CONTENT)
async def logout_all(auth: Current, svc: Svc, db: DbSession) -> Response:
    await svc.logout_all(auth.user.id)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/me", response_model=UserOut)
async def me(auth: Current) -> UserOut:
    return user_out(auth.user)
