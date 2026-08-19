from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    # API configuration
    PROJECT_NAME: str = "Whatnot Brazza API"
    API_V1_STR: str = "/api/v1"
    
    # Security
    SECRET_KEY: str = "supersecretkeyforbrazza2026"
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 1440 # 24 hours
    
    # Database
    DATABASE_URL: str = "postgresql://postgres:postgrespassword@localhost:5432/whatnotbrazza"
    
    # QR Code config (secret for signing delivery tokens)
    QR_SECRET_KEY: str = "qrsecretkeyforbrazzadeliveries2026"

    model_config = SettingsConfigDict(
        env_file=".env",
        case_sensitive=True,
        extra="ignore"
    )

settings = Settings()
