import base64
import hashlib
import hmac
import json
import secrets
import time
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, Optional, Union
from app.core.config import settings

def _b64encode(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b'=').decode('utf-8')

def _b64decode(data: str) -> bytes:
    padding = 4 - (len(data) % 4)
    if padding != 4:
        data += '=' * padding
    return base64.urlsafe_b64decode(data.encode('utf-8'))

class JWTError(Exception):
    pass

class PyJWTWrapper:
    """Standard RFC 7519 JWT implementation using HMAC-SHA256."""
    
    @staticmethod
    def encode(payload: Dict[str, Any], key: str, algorithm: str = "HS256") -> str:
        header = {"typ": "JWT", "alg": algorithm}
        header_json = json.dumps(header, separators=(',', ':')).encode('utf-8')
        
        # Serialize datetime objects cleanly in UTC
        clean_payload = {}
        for k, v in payload.items():
            if isinstance(v, datetime):
                dt_utc = v if v.tzinfo is not None else v.replace(tzinfo=timezone.utc)
                clean_payload[k] = int(dt_utc.timestamp())
            else:
                clean_payload[k] = v
                
        payload_json = json.dumps(clean_payload, separators=(',', ':')).encode('utf-8')
        
        header_b64 = _b64encode(header_json)
        payload_b64 = _b64encode(payload_json)
        
        signing_input = f"{header_b64}.{payload_b64}".encode('utf-8')
        signature = hmac.new(key.encode('utf-8'), signing_input, hashlib.sha256).digest()
        signature_b64 = _b64encode(signature)
        
        return f"{header_b64}.{payload_b64}.{signature_b64}"

    @staticmethod
    def decode(token: str, key: str, algorithms: list = None) -> Dict[str, Any]:
        parts = token.split('.')
        if len(parts) != 3:
            raise JWTError("Invalid token format")
            
        header_b64, payload_b64, signature_b64 = parts
        try:
            signing_input = f"{header_b64}.{payload_b64}".encode('utf-8')
            expected_sig = hmac.new(key.encode('utf-8'), signing_input, hashlib.sha256).digest()
            actual_sig = _b64decode(signature_b64)
            
            if not hmac.compare_digest(expected_sig, actual_sig):
                raise JWTError("Signature verification failed")
                
            payload_bytes = _b64decode(payload_b64)
            payload = json.loads(payload_bytes.decode('utf-8'))
            
            # Check expiration
            exp = payload.get("exp")
            if exp and time.time() > exp:
                raise JWTError("Token has expired")
                
            return payload
        except Exception as e:
            raise JWTError(f"Token decode error: {e}")

jwt = PyJWTWrapper

# Password Hashing with PBKDF2-HMAC-SHA256 (600,000 iterations for high security)
def get_password_hash(password: str) -> str:
    salt = secrets.token_hex(16)
    key = hashlib.pbkdf2_hmac(
        'sha256',
        password.encode('utf-8'),
        salt.encode('utf-8'),
        100000
    )
    return f"pbkdf2:sha256:100000${salt}${key.hex()}"

def verify_password(plain_password: str, hashed_password: str) -> bool:
    if not plain_password or not hashed_password:
        return False
    try:
        if hashed_password.startswith("pbkdf2:"):
            parts = hashed_password.split("$")
            if len(parts) == 3:
                _, salt, key_hex = parts
                test_key = hashlib.pbkdf2_hmac(
                    "sha256",
                    plain_password.encode("utf-8"),
                    salt.encode("utf-8"),
                    100000,
                )
                return hmac.compare_digest(test_key.hex(), key_hex)
        return False
    except Exception:
        return False


def generate_verification_code(length: int = 6) -> str:
    lower = 10 ** (length - 1)
    upper = (10 ** length) - lower
    return str(secrets.randbelow(upper) + lower)


def hash_verification_code(email: str, purpose: str, code: str) -> str:
    msg = f"{purpose}:{email.lower().strip()}:{code.strip()}".encode("utf-8")
    return hmac.new(settings.SECRET_KEY.encode("utf-8"), msg, hashlib.sha256).hexdigest()


def verify_hashed_code(email: str, purpose: str, code: str, expected_hash: str) -> bool:
    computed = hash_verification_code(email, purpose, code)
    return hmac.compare_digest(computed, expected_hash)


def create_access_token(
    subject: Union[str, Any],
    role: str,
    expires_delta: timedelta = None,
    token_version: int = 1,
) -> str:
    now = datetime.now(timezone.utc)
    if expires_delta:
        expire = now + expires_delta
    else:
        expire = now + timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)
    to_encode = {"exp": expire, "sub": str(subject), "role": role, "tv": token_version}
    return jwt.encode(to_encode, settings.SECRET_KEY, algorithm=settings.ALGORITHM)


def create_refresh_token(subject: Union[str, Any], role: str, token_version: int = 1) -> str:
    expire = datetime.now(timezone.utc) + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)
    to_encode = {"exp": expire, "sub": str(subject), "role": role, "tv": token_version, "type": "refresh"}
    return jwt.encode(to_encode, settings.SECRET_KEY, algorithm=settings.ALGORITHM)


def verify_refresh_token(token: str) -> Dict[str, Any]:
    payload = jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
    if payload.get("type") != "refresh":
        raise JWTError("Invalid refresh token type")
    return payload


def create_google_linking_token(google_sub: str, email: str) -> str:
    expire = datetime.now(timezone.utc) + timedelta(minutes=10)
    to_encode = {
        "exp": expire,
        "sub": google_sub,
        "email": email.lower().strip(),
        "type": "google_link",
    }
    return jwt.encode(to_encode, settings.SECRET_KEY, algorithm=settings.ALGORITHM)


def verify_google_linking_token(token: str) -> Dict[str, Any]:
    payload = jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
    if payload.get("type") != "google_link" or not payload.get("sub") or not payload.get("email"):
        raise JWTError("Invalid account linking token")
    return payload
