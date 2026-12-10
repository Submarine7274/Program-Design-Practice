from concurrent import futures
import grpc
import simple_pb2
import simple_pb2_grpc
# 模擬資料庫：{學號: (姓名, 分數)}
DB = {"001": ("王小明", 95), "002": ("李小華", 88)}
class QueryServicer(simple_pb2_grpc.QueryServiceServicer):
    def GetName(self, request, context):
        name = DB.get(request.id, ("查無此人", 0))[0]
        return simple_pb2.NameResponse(name=name)
    def GetScore(self, request, context):
        score = DB.get(request.id, ("", -1))[1]
        return simple_pb2.ScoreResponse(score=score)
server = grpc.server(futures.ThreadPoolExecutor(max_workers=2))
simple_pb2_grpc.add_QueryServiceServicer_to_server(QueryServicer(),
server)
server.add_insecure_port("[::]:50051")
server.start()
print("Server A 已啟動...")
server.wait_for_termination()