// P1-OCC-12 room photos: the same places at move-in and move-out, seen by owner and tenant.
import { assert, db, fails, home, ok, owner, resident, row, setToday, test } from "./kit.ts";

setToday("2026-12-10");
test("photos are saved for a lease, at move-in and move-out, also after the tenant left", async () => {
  const o = await owner(), h = await home(o), key = (n: string) => `rooms/${o.org}/${n}.jpg`, add = (b: object) => o.post(`/leases/${h.lease}/room-photos`, b);
  const p = ok(await add({ stage: "IN", place: "FAN", fileKey: key("1") }), 201);
  const s = await row(db`select * from room_photos where id = ${p.id}`);
  assert.deepEqual([s.leaseId, s.occupantId, s.stage, s.place, s.createdBy], [h.lease, h.occupant, "IN", "FAN", o.id]);
  fails(await add({ stage: "IN", place: "CAR", fileKey: key("2") }), 400, "VALIDATION_FAILED", "place");
  fails(await add({ stage: "IN", place: "FAN", fileKey: `documents/${o.org}/2.jpg` }), 400, "VALIDATION_FAILED", "fileKey");
  fails(await add({ stage: "IN", place: "FAN", fileKey: `rooms/${crypto.randomUUID()}/2.jpg` }), 400, "VALIDATION_FAILED", "fileKey");
  ok(await o.post(`/leases/${h.lease}/move-out`, { endDate: "2026-12-10", refundMode: "UPI" }));
  ok(await add({ stage: "OUT", place: "FAN", fileKey: key("3") }), 201);
  fails(await (await owner()).del(`/room-photos/${p.id}`), 404, "NOT_FOUND");
  ok(await o.del(`/room-photos/${p.id}`), 204);
  fails(await o.del(`/room-photos/${p.id}`), 404, "NOT_FOUND");
  assert.equal((await db`select 1 from room_photos where lease_id = ${h.lease} and deleted_at is null`).length, 1);
});
test("another owner cannot add; the tenant opens the photos of their own room only", async () => {
  const o = await owner(), h = await home(o), h2 = await home(o, { phone: "+919812300002" }), x = await owner(), r = await resident(o, h);
  fails(await x.post(`/leases/${h.lease}/room-photos`, { stage: "IN", place: "FAN", fileKey: `rooms/${x.org}/1.jpg` }), 404, "NOT_FOUND");
  const mine = `rooms/${o.org}/1.jpg`, theirs = `rooms/${o.org}/2.jpg`;
  ok(await o.post(`/leases/${h.lease}/room-photos`, { stage: "IN", place: "TAPS", fileKey: mine }), 201);
  ok(await o.post(`/leases/${h2.lease}/room-photos`, { stage: "IN", place: "TAPS", fileKey: theirs }), 201);
  assert.match(ok(await r.get("/resident/files?key=" + mine)).url, /1\.jpg/);
  fails(await r.get("/resident/files?key=" + theirs), 404, "NOT_FOUND");
});
