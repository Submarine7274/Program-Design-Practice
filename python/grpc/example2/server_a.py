from concurrent import futures
import grpc
import grade_pb2
import grade_pb2_grpc
import sys

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8")
# 模擬成績資料庫：{學號: {科目: 分數}}
GRADES_DB = {
    "S001": {"OS": 90, "Network": 85, "Algorithm": 95},
    "S002": {"OS": 72, "Network": 68, "Algorithm": 80},
}
class GradeServicer(grade_pb2_grpc.GradeServiceServicer):
# 處理詢問 1：查詢單科成績
    def GetSubjectScore(self, request, context):
        print(f"[Server A] 收到單科查詢 -> 學號: {request.student_id}, 科目: {request.subject}")
        student_grades = GRADES_DB.get(request.student_id, {})
        score = student_grades.get(request.subject,
        -1) # 查無資料回傳 -1
        return grade_pb2.ScoreResponse(score=score)
# 處理詢問 2：查詢平均成績
    def GetAverageScore(self, request, context):
        print(f"[Server A] 收到平均查詢 -> 學號: {request.student_id}")
        student_grades = GRADES_DB.get(request.student_id)
        if not student_grades:
            return grade_pb2.AverageResponse(average=-1.0)
        avg = sum(student_grades.values()) / len(student_grades)
        return grade_pb2.AverageResponse(average=round(avg, 2))
def serve():
    server = grpc.server(futures.ThreadPoolExecutor(max_workers=2))
    grade_pb2_grpc.add_GradeServiceServicer_to_server(GradeServicer(), server)        
    server.add_insecure_port("[::]:50051")
    server.start()
    print("Server A (成績伺服器) 已啟動，監聽埠號 50051...")
    server.wait_for_termination()
if __name__ == "__main__":
    serve()