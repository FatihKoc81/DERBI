import asyncio, json, secrets
from websockets.asyncio.client import connect
from websockets.exceptions import ConnectionClosed
URL="ws://127.0.0.1:18759/derbi/v1/rooms/"
async def expect(ws,t,timeout=5):
    while True:
        msg=json.loads(await asyncio.wait_for(ws.recv(),timeout))
        if msg.get("t")==t:return msg
async def join(code,seat,token):
    w=await connect(URL+code)
    await expect(w,"hello_required")
    await w.send(json.dumps({"t":"hello","v":1,"seat":seat,"token":token}))
    return w
async def test():
    code=secrets.token_hex(10).upper(); ht=secrets.token_hex(32); gt=secrets.token_hex(32)
    nohost=await join(code,1,gt); assert (await expect(nohost,"error"))["message"]=="room_not_found";await nohost.close()
    h=await join(code,0,ht); assert (await expect(h,"welcome"))["seat"]==0
    g=await join(code,1,gt); assert (await expect(g,"welcome"))["seat"]==1
    assert (await expect(g,"presence"))["connected"]==2
    intr=await join(code,1,secrets.token_hex(32));assert (await expect(intr,"error"))["message"]=="seat_taken";await intr.close()
    await h.send(json.dumps({"t":"start","config":{"home":0,"away":1}}))
    assert (await expect(h,"start"))["config"]=={"home":0,"away":1}
    assert (await expect(g,"start"))["config"]=={"home":0,"away":1}
    await g.send(json.dumps({"t":"input","seq":1,"stick":[0.75,0.1],"buttons":32,"pressed":32,"released":0}))
    assert (await expect(h,"input"))["stick"]==[0.75,0.1]
    state={"state":"play","st":1.1,"clock":15,"half":1,"score":[0,0],"added":[0,0,0,0],"dir":[1,-1],"players":[],"ball":[1,0,0],"bv":[0,0,0],"camera":[1,2,3],"rot":[0,0,0],"fov":40,"holder":"","controlled":["",""],"restart":"kickoff","restart_team":0,"taker":"","charge":[0,0],"charging":["",""]}
    await h.send(json.dumps({"t":"state","seq":1,"snapshot":state}))
    assert (await expect(g,"state"))["snapshot"]["clock"]==15
    await g.send(json.dumps({"t":"state","seq":2,"snapshot":state}))
    assert (await expect(g,"error"))["message"]=="invalid_state"
    await g.close()
    # Server retains seat credential during *unexpected* disconnect; real guest can resume.
    g=await join(code,1,gt);assert (await expect(g,"welcome"))["started"]
    await g.send(json.dumps({"t":"resume"}));assert (await expect(g,"resume"))["config"]=={"home":0,"away":1}
    await g.send(json.dumps({"t":"ping","stamp":123}));assert (await expect(g,"pong"))["stamp"]==123
    await h.send(json.dumps({"t":"leave"}));assert (await expect(g,"ended"))["t"]=="ended"
    await h.close();await g.close()
    print("DERBI RELAY PROTOCOL PASS: real transport, room isolation, guest spoof rejected, roles, reconnect, leave")
asyncio.run(test())
