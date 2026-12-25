"""Event-loop latency during logins, and query plans with realistic volume. Run from apps/backend."""
import asyncio, os, statistics, sys, time, uuid
sys.path.insert(0, os.getcwd())
os.environ["MONVEX_ENV"]="test"
os.environ["MONVEX_DATABASE_URL"]=os.environ["BENCH_DB"]
os.environ["MONVEX_JWT_SECRET"]="bench-only-"+"x"*40
os.environ["MONVEX_RATE_LIMIT_AUTH_PER_MINUTE"]="100000"
import httpx
from sqlalchemy import insert, text
from app.core.config import get_settings
from app.db.models import Base, Network, Asset
from app.db.session import init_engine, dispose_engine
from app.domain.catalog import ASSETS, NETWORKS
from app.main import create_app

async def main():
    eng = init_engine(get_settings())
    async with eng.begin() as c:
        await c.run_sync(Base.metadata.drop_all); await c.run_sync(Base.metadata.create_all)
        await c.execute(insert(Network), NETWORKS); await c.execute(insert(Asset), ASSETS)
    app=create_app(get_settings())
    async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://t/v1") as cl:
        for i in range(12):
            r=await cl.post("/auth/register",json={"email":f"b{i}@example.com","password":"correct-horse-battery-9"}); assert r.status_code==201,r.text
        lat=[]; stop=False
        async def ping():
            while not stop:
                t=time.perf_counter(); await asyncio.sleep(0.002); lat.append((time.perf_counter()-t-0.002)*1000)
        p=asyncio.create_task(ping()); await asyncio.sleep(0.05)
        t=time.perf_counter()
        for _ in range(3):
            rs=await asyncio.gather(*[cl.post("/auth/login",json={"email":f"b{i}@example.com","password":"correct-horse-battery-9"}) for i in range(12)])
            assert all(r.status_code==200 for r in rs)
        wall=time.perf_counter()-t; stop=True; await p
        lat.sort(); print(f"logins=36 wall={wall:.2f}s loop_stall_ms max={lat[-1]:.0f} p99={lat[int(len(lat)*.99)]:.0f} median={statistics.median(lat):.2f}")
    if eng.dialect.name=="postgresql":
        async with eng.begin() as c:
            uid=(await c.execute(text("select id from users limit 1"))).scalar()
            await c.execute(text("""insert into payment_requests(id,public_id,user_id,mode,network_id,asset_id,receive_address,amount,status,expires_at,created_at,updated_at)
              select gen_random_uuid(),'pr_'||i,(select id from users offset (i%12) limit 1),'TESTNET','tron-nile','trx-nile','T'||i,i,case when i%100=0 then 'open' else 'expired' end,now()+interval '1 day',now()-(i||' seconds')::interval,now() from generate_series(1,60000) i"""))
            await c.execute(text("""insert into audit_events(created_at,actor_type,actor_id,action,outcome)
              select now()-(i||' seconds')::interval,'user',(select id::text from users offset (i%12) limit 1),case when i%3=0 then 'auth.login' else 'profile.updated' end,'success' from generate_series(1,60000) i"""))
        async with eng.connect() as c:
            await c.execute(text("analyze payment_requests")); await c.execute(text("analyze audit_events"))
            for name,q in {
              "pr_list":f"select * from payment_requests where user_id='{uid}' and mode='TESTNET' order by created_at desc, id desc limit 26",
              "pr_poller":"select * from payment_requests where status in ('open','pending_verification') and mode<>'DEMO' limit 50",
              "security_events":f"select * from audit_events where actor_id='{uid}' and action like 'auth.%' order by created_at desc limit 50"}.items():
                rows=(await c.execute(text("explain (analyze, buffers) "+q))).scalars().all()
                print(name,"|",rows[0].strip()[:110],"|",rows[-1])
                for r in rows:
                    if "Scan" in r: print("    ",r.strip()[:140])
    async with eng.begin() as c: await c.run_sync(Base.metadata.drop_all)
    await dispose_engine()
asyncio.run(main())
