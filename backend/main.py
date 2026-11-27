"""
GRAVORA Model Generator - Backend Geometry API Server.
Desktop-local REST service powering Flutter with computational geometry,
slicing, interlocking joints, and sheet nesting.
"""

import sys
import os

# Ensure the repository root is in sys.path so 'import backend....' works
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)

import uvicorn
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from backend.api.routes import router

app = FastAPI(
    title="GRAVORA Geometry Engine",
    description="High-precision 3D mesh to laser-cut interlocking kit generator.",
    version="1.0.0",
)

# Enable CORS for Flutter Desktop and Web clients
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(router)


@app.get("/")
def root():
    return {
        "app": "GRAVORA MODEL GENERATOR",
        "subtitle": "3D Model → Laser-Cut Assembly Kit",
        "status": "online",
        "docs": "/docs",
    }


def start_server(host: str = "127.0.0.1", port: int = 8765):
    print(f"Starting GRAVORA Geometry Engine on http://{host}:{port} ...")
    uvicorn.run(app, host=host, port=port, log_level="info")


if __name__ == "__main__":
    start_server()

