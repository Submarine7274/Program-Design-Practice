import grpc
import simple_pb2
import simple_pb2_grpc
with grpc.insecure_channel("localhost:50051") as channel:
    stub = simple_pb2_grpc.QueryServiceStub(channel)
    # 詢問 1：查詢姓名
    res1 = stub.GetName(simple_pb2.QueryRequest(id="001"))
    print("查詢姓名：", res1.name)
    # 詢問 2：查詢分數
    res2 = stub.GetScore(simple_pb2.QueryRequest(id="001"))
    print("查詢分數：", res2.score)