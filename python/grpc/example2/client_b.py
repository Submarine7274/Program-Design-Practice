# -*- coding: utf-8 -*-
# 宣告此原始碼檔案採用 UTF-8 編碼，確保 Python 直譯器正確讀取檔案中的中文字串與註解

import sys
import grpc
import grade_pb2
import grade_pb2_grpc

# 強制將標準輸出 (stdout) 與標準錯誤 (stderr) 的編碼設定為 UTF-8
# 避免在預設編碼非 UTF-8 的終端機（如 Windows CP950 或極簡 Linux 環境）執行 print() 時出現亂碼或 UnicodeEncodeError
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8")


def run():
    # 建立通往本機 50051 埠號 (Server A) 的不加密 gRPC 連線通道
    # 使用 with 語法（Context Manager）可確保程式區塊結束時自動關閉連線、釋放網路資源
    with grpc.insecure_channel("localhost:50051") as channel:
        # 透過通道建立 Stub 物件，負責將本地函式呼叫封裝成網路請求傳送給 Server A
        stub = grade_pb2_grpc.GradeServiceStub(channel)

        # 詢問 1：查詢 S001 的 OS 成績
        # 透過 grade_pb2 產生的 SubjectRequest 物件封裝查詢參數，並呼叫遠端的 GetSubjectScore 方法
        res1 = stub.GetSubjectScore(
            grade_pb2.SubjectRequest(student_id="S001", subject="OS")
        )
        # 印出 Server A 回傳的單科成績（res1.score 對應 .proto 檔案中定義的回傳欄位）
        print(f"[Client B] S001 的 OS 成績：{res1.score} 分")

        # 詢問 2：查詢 S001 的總平均成績
        # 封裝 StudentRequest 物件，呼叫遠端的 GetAverageScore 方法
        res2 = stub.GetAverageScore(
            grade_pb2.StudentRequest(student_id="S001")
        )
        # 印出 Server A 回傳的總平均成績
        print(f"[Client B] S001 的總平均：{res2.average} 分")


# 確保只有在此檔案被直接執行時才會呼叫 run()；若被其他程式 import 則不會自動觸發
if __name__ == "__main__":
    run()