from integration.preview_overlay import install_preview_overlay

# Install project-specific fixes before creating the FastAPI app.
install_preview_overlay()

from app.main import create_app

app = create_app()
