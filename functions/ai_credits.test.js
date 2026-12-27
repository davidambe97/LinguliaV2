const assert = require("node:assert/strict");
const {test} = require("node:test");
const {aiCredits} = require("./ai_credits");

/**
 * @param {object} initial Server data.
 * @return {object} Test ledger.
 */
function fixture(initial = {}) {
  let doc = initial;
  let now = Date.UTC(2026, 11, 1);
  let queue = Promise.resolve();
  const ref = {
    collection: () => ref,
    doc: () => ref,
    get: async () => ({data: () => structuredClone(doc)}),
  };
  const db = {
    collection: () => ref,
    runTransaction(work) {
      const task = queue.then(async () => {
        let next;
        const result = await work({
          get: () => ref.get(),
          set: (_, data, {mergeFields}) => {
            next = {...doc};
            for (const field of mergeFields) next[field] = data[field];
          },
        });
        if (next) doc = next;
        return result;
      });
      queue = task.catch(() => {});
      return task;
    },
  };
  return {
    ledger: aiCredits(db, "user", () => now),
    setTime: (value) => {
      now = value;
    },
  };
}

test("Free signup starts at fifty; concurrent requests cannot overspend",
    async () => {
      const {ledger} = fixture();
      assert.deepEqual(await ledger.status(), {
        plan: "free",
        plus: false,
        adFree: false,
        monthlyAllowance: 50,
        used: 0,
        remaining: 50,
        purchasedCredits: 0,
        resetDate: "2027-01-01",
      });
      const results = await Promise.allSettled(
          Array.from({length: 53}, () => ledger.reserve()),
      );
      const holds = results.filter((r) => r.status === "fulfilled");
      assert.equal(holds.length, 50);
      assert(results.filter((r) => r.status === "rejected")
          .every((r) => r.reason.code === "resource-exhausted"));
      assert.equal((await ledger.status()).remaining, 0);
      await ledger.settle(holds[0].value, false);
      await ledger.settle(holds[0].value, false);
      assert.equal((await ledger.status()).remaining, 1);
      await ledger.settle(holds[1].value, true);
      assert.equal((await ledger.status()).remaining, 1);
    });

test("After signup month, Free receives 10 credits each month", async () => {
  const {ledger, setTime} = fixture();
  assert.equal((await ledger.status()).monthlyAllowance, 50);
  setTime(Date.UTC(2027, 0, 1));
  const status = await ledger.status();
  assert.equal(status.plan, "free");
  assert.equal(status.monthlyAllowance, 10);
  assert.equal(status.remaining, 10);
  assert.equal(status.used, 0);
  const results = await Promise.allSettled(
      Array.from({length: 13}, () => ledger.reserve()),
  );
  assert.equal(results.filter((r) => r.status === "fulfilled").length, 10);
  assert.equal((await ledger.status()).remaining, 0);
});

test("Plus keeps 100 monthly credits before top-ups", async () => {
  const {ledger, setTime} = fixture({
    plan: "plus", topUpCredits: 50, month: "2026-12", used: 99,
    signupMonth: "2026-12",
  });
  assert.equal((await ledger.status()).monthlyAllowance, 100);
  const monthly = await ledger.reserve();
  const extra = await ledger.reserve();
  assert.equal((await ledger.status()).remaining, 49);
  await ledger.settle(monthly, false);
  await ledger.settle(extra, true);
  assert.equal((await ledger.status()).plan, "plus");
  assert.equal((await ledger.status()).remaining, 50);
  assert.equal((await ledger.status()).adFree, true);
  setTime(Date.UTC(2027, 0, 1));
  assert.equal((await ledger.status()).monthlyAllowance, 100);
  assert.equal((await ledger.status()).remaining, 149);
});

test("An interrupted call expires without a permanent charge", async () => {
  const {ledger, setTime} = fixture();
  const id = await ledger.reserve();
  assert.equal((await ledger.status()).remaining, 49);
  setTime(Date.UTC(2026, 11, 1, 0, 6));
  assert.equal((await ledger.status()).remaining, 50);
  await assert.rejects(ledger.settle(id, true), {code: "aborted"});
});

test("Purchased top-ups still spend after the free signup 50 are used",
    async () => {
      const {ledger} = fixture({
        plan: "free", topUpCredits: 50, month: "2026-12", used: 50,
        signupMonth: "2026-12",
      });
      assert.equal((await ledger.status()).remaining, 50);
      assert.equal((await ledger.status()).purchasedCredits, 50);
      const id = await ledger.reserve();
      await ledger.settle(id, true);
      const status = await ledger.status();
      assert.equal(status.monthlyAllowance, 50);
      assert.equal(status.used, 50);
      assert.equal(status.purchasedCredits, 49);
      assert.equal(status.remaining, 49);
    });

test("A store credit grant is applied once", async () => {
  const {ledger} = fixture();
  await ledger.applyStoreState({
    plus: false,
    adFree: true,
    creditGrants: [{id: "txn-1", credits: 50}],
  });
  await ledger.applyStoreState({
    plus: false,
    adFree: true,
    creditGrants: [{id: "txn-1", credits: 50}],
  });
  const status = await ledger.status();
  assert.equal(status.purchasedCredits, 50);
  assert.equal(status.remaining, 100);
  assert.equal(status.monthlyAllowance, 50);
  assert.equal(status.adFree, true);
});

test("Top-up holds remain reserved across the monthly boundary", async () => {
  const {ledger, setTime} = fixture({
    plan: "free", topUpCredits: 1, month: "2026-12", used: 50,
    signupMonth: "2026-12",
  });
  setTime(Date.UTC(2026, 11, 31, 23, 59));
  const topUp = await ledger.reserve();
  setTime(Date.UTC(2027, 0, 1));
  assert.equal((await ledger.status()).remaining, 10);
  await ledger.settle(topUp, false);
  assert.equal((await ledger.status()).remaining, 11);
});
