# -*- coding: utf-8 -*-
# 宣告此原始碼檔案採用 UTF-8 編碼，確保 Python 直譯器正確讀取檔案中的中文字串與註解

import sys
from datetime import date, datetime
from typing import List, Optional

from fastapi import FastAPI, HTTPException, Query, Request, status
from fastapi.encoders import jsonable_encoder
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field, model_validator

# 強制將標準輸出 (stdout) 與標準錯誤 (stderr) 的編碼設定為 UTF-8
# 避免在 Windows CMD/PowerShell (預設 CP950) 或未設語系的 Linux 環境輸出中文 log 時產生亂碼或 UnicodeEncodeError
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8")


# 自訂 JSON 回應類別：明確在 HTTP Header 加上 charset=utf-8
# FastAPI 預設的 JSONResponse 底層雖已採用 ensure_ascii=False 與 UTF-8 位元組編碼，
# 但預設 Content-Type 僅為 "application/json"（未標明 charset）；
# 部分舊版用戶端（如 Windows PowerShell 5.1 的 Invoke-RestMethod 或特定測試工具）可能以系統預設編碼解讀而造成中文亂碼
class UTF8JSONResponse(JSONResponse):
    media_type = "application/json; charset=utf-8"


# 建立 FastAPI 應用程式實例，並將所有路由的預設回應類別指定為 UTF8JSONResponse
app = FastAPI(
    title="行事曆 RESTful API",
    version="1.0.0",
    default_response_class=UTF8JSONResponse,
)


# 統一處理 HTTPException（例如 404「找不到該行程」），確保錯誤回應同樣帶有 charset=utf-8 標頭
@app.exception_handler(HTTPException)
async def utf8_http_exception_handler(request: Request, exc: HTTPException):
    return UTF8JSONResponse(
        status_code=exc.status_code,
        content={"detail": exc.detail},
        headers=exc.headers,
    )


# 統一處理資料驗證錯誤（例如 422「結束時間必須晚於開始時間」），確保驗證錯誤中的中文同樣帶有 charset=utf-8 標頭
@app.exception_handler(RequestValidationError)
async def utf8_validation_exception_handler(request: Request, exc: RequestValidationError):
    return UTF8JSONResponse(
        status_code=422,
        content={"detail": jsonable_encoder(exc.errors())},
    )


# 1. 定義資料模型與驗證規則
class EventBase(BaseModel):
    # 使用 Field 定義欄位的長度限制與 Swagger API 文件說明；"..." 代表必填欄位
    title: str = Field(..., min_length=1, max_length=100, description="行程標題")
    description: Optional[str] = Field(None, description="行程詳細說明")
    location: Optional[str] = Field(None, description="地點")
    start_time: datetime = Field(
        ..., description="開始時間 (ISO 8601 格式，例如 2026-11-20T09:00:00)"
    )
    end_time: datetime = Field(
        ..., description="結束時間 (ISO 8601 格式，例如 2026-11-20T10:30:00)"
    )

    # 自動驗證：結束時間必須晚於開始時間
    # mode="after" 表示在 Pydantic 完成各欄位型別轉換與基本驗證後，再執行跨欄位的時間順序檢查
    @model_validator(mode="after")
    def check_time_order(self):
        if self.end_time <= self.start_time:
            raise ValueError("結束時間必須晚於開始時間")
        return self


# 用於新增 (POST) 與更新 (PUT) 行程的輸入模型，繼承 EventBase 的所有欄位與驗證規則（不含 id）
class EventCreate(EventBase):
    pass


# 用於 API 回傳的資料模型，在 EventBase 基礎上額外包含由系統指派的 id
class EventResponse(EventBase):
    id: int


# 模擬資料庫 (預先放入兩筆範例行程)
fake_calendar_db: List[EventResponse] = [
    EventResponse(
        id=1,
        title="專案啟動會議",
        description="討論 FastAPI 行事曆架構",
        location="會議室 A",
        start_time=datetime(2026, 11, 20, 10, 0),
        end_time=datetime(2026, 11, 20, 11, 30),
    ),
    EventResponse(
        id=2,
        title="牙醫回診",
        description="定期洗牙",
        location="台中市西屯區診所",
        start_time=datetime(2026, 11, 22, 15, 0),
        end_time=datetime(2026, 11, 22, 16, 0),
    ),
]


# 2. 定義 API 路由


# [GET] 查詢行程 (支援依日期區間篩選，並依開始時間排序)
@app.get("/events", response_model=List[EventResponse], tags=["Events"])
def get_events(
    start_date: Optional[date] = Query(None, description="篩選起始日期 (YYYY-MM-DD)"),
    end_date: Optional[date] = Query(None, description="篩選結束日期 (YYYY-MM-DD)"),
):
    results = fake_calendar_db

    # 若有提供 start_date，篩選出開始日期大於等於 start_date 的行程
    if start_date:
        results = [e for e in results if e.start_time.date() >= start_date]
    # 若有提供 end_date，篩選出結束日期小於等於 end_date 的行程
    if end_date:
        results = [e for e in results if e.end_time.date() <= end_date]

    # 依照開始時間由早到晚排序後回傳
    return sorted(results, key=lambda x: x.start_time)


# [GET] 取得單一行程
@app.get("/events/{event_id}", response_model=EventResponse, tags=["Events"])
def get_event(event_id: int):
    for event in fake_calendar_db:
        if event.id == event_id:
            return event
    # 若遍歷後找不到對應 id，回傳 HTTP 404 Not Found
    raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="找不到該行程")


# [POST] 新增行程
@app.post(
    "/events",
    response_model=EventResponse,
    status_code=status.HTTP_201_CREATED,
    tags=["Events"],
)
def create_event(event: EventCreate):
    # 計算新行程的遞增 id；若目前資料庫為空則以 default=0 計算，第一筆 id 會是 1
    new_id = max([e.id for e in fake_calendar_db], default=0) + 1
    # 使用 Pydantic v2 的 model_dump() 將輸入模型轉為字典，再解包建立 EventResponse
    new_event = EventResponse(id=new_id, **event.model_dump())
    fake_calendar_db.append(new_event)
    return new_event


# [PUT] 更新行程
@app.put("/events/{event_id}", response_model=EventResponse, tags=["Events"])
def update_event(event_id: int, updated_event: EventCreate):
    for index, event in enumerate(fake_calendar_db):
        if event.id == event_id:
            # 保留原本的 event_id，以新的資料覆蓋原索引位置的行程物件
            new_event = EventResponse(id=event_id, **updated_event.model_dump())
            fake_calendar_db[index] = new_event
            return new_event
    raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="找不到該行程")


# [DELETE] 刪除行程
@app.delete(
    "/events/{event_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    tags=["Events"],
)
def delete_event(event_id: int):
    for index, event in enumerate(fake_calendar_db):
        if event.id == event_id:
            # 依索引移除該筆行程；HTTP 204 規範不回傳回應主體，故直接 return
            fake_calendar_db.pop(index)
            return
    raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="找不到該行程")