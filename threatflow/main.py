from fastapi import FastAPI

from threatflow.api.assist import router as assist_router
from threatflow.api.follow_up import router as followup_router

app = FastAPI()

app.include_router(assist_router)
app.include_router(followup_router)