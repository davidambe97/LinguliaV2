const {randomUUID} = require("node:crypto");
const {HttpsError} = require("firebase-functions/v2/https");

// Longer than the callable timeout. A terminated invocation cannot hold a
// credit indefinitely, even if its catch/finally never got to run.
const HOLD_MS = 5 * 60 * 1000;
const MONTHLY = {free: 50, plus: 100};

/**
 * @param {number} now Current time in milliseconds.
 * @return {string} UTC billing month.
 */
function monthOf(now) {
  return new Date(now).toISOString().slice(0, 7);
}

/**
 * @param {object} data Stored billing fields.
 * @param {number} now Current time in milliseconds.
 * @return {object} Active ledger.
 */
function activeLedger(data, now) {
  const month = monthOf(now);
  const holds = Object.fromEntries(Object.entries(data.holds || {})
      .filter(([, hold]) => hold.expiresAt > now));
  const used = data.month === month ? (data.used || 0) : 0;
  const plan = data.plan === "plus" ? "plus" : "free";
  return {
    month,
    holds,
    used,
    plan,
    topUpCredits: data.topUpCredits || 0,
    adFree: data.adFree === true,
    processedPurchases: data.processedPurchases || {},
  };
}

/**
 * @param {object} ledger Active ledger.
 * @return {object} Balance net of reservations.
 */
function balance(ledger) {
  const holds = Object.values(ledger.holds);
  const included = MONTHLY[ledger.plan];
  const monthlyRemaining = Math.max(0, included - ledger.used -
    holds.filter((h) => h.bucket === "monthly" && h.month === ledger.month)
        .length);
  const topUpRemaining = Math.max(0, ledger.topUpCredits -
    holds.filter((h) => h.bucket === "topUp").length);
  const reset = new Date(Date.UTC(
      Number(ledger.month.slice(0, 4)),
      Number(ledger.month.slice(5, 7)),
      1,
  ));
  const plus = ledger.plan === "plus";
  const permanentAdFree = ledger.adFree === true;
  return {
    plan: ledger.plan,
    plus,
    adFree: plus || permanentAdFree,
    monthlyAllowance: included,
    used: ledger.used,
    remaining: monthlyRemaining + topUpRemaining,
    purchasedCredits: topUpRemaining,
    resetDate: reset.toISOString().slice(0, 10),
  };
}

/**
 * Transactional, per-user ledger under the existing server-only rules.
 * The monthly allowance resets on the first of each UTC month; any future
 * server-granted top-ups carry over and are consumed after the allowance.
 * @param {object} db Firestore Admin SDK.
 * @param {string} uid Authenticated user's ID.
 * @param {function(): number} clock Clock, injectable in tests.
 * @return {object} Status and one-credit reservation operations.
 */
function aiCredits(db, uid, clock = Date.now) {
  const ref = db.collection("users").doc(uid).collection("_server")
      .doc("ai_billing");
  return {
    async status() {
      const snap = await ref.get();
      return balance(activeLedger(snap.data() || {}, clock()));
    },
    async reserve() {
      const id = randomUUID();
      await db.runTransaction(async (tx) => {
        const now = clock();
        const ledger = activeLedger((await tx.get(ref)).data() || {}, now);
        const {remaining} = balance(ledger);
        if (remaining < 1) {
          throw new HttpsError(
              "resource-exhausted", "You have no AI credits remaining.",
          );
        }
        const monthlyOnly = balance({...ledger, topUpCredits: 0}).remaining;
        ledger.holds[id] = {
          bucket: monthlyOnly > 0 ? "monthly" : "topUp",
          month: ledger.month,
          expiresAt: now + HOLD_MS,
        };
        tx.set(ref, ledger, {mergeFields: [
          "month", "used", "topUpCredits", "holds", "plan", "adFree",
        ]});
      });
      return id;
    },
    async settle(id, success) {
      await db.runTransaction(async (tx) => {
        const ledger = activeLedger((await tx.get(ref)).data() || {}, clock());
        const hold = ledger.holds[id];
        if (!hold) {
          if (success) {
            throw new HttpsError("aborted", "AI credit reservation expired.");
          }
          return;
        }
        delete ledger.holds[id];
        if (success && hold.bucket === "topUp") ledger.topUpCredits--;
        if (success && hold.bucket === "monthly" &&
            hold.month === ledger.month) ledger.used++;
        tx.set(ref, ledger, {mergeFields: [
          "month", "used", "topUpCredits", "holds", "plan", "adFree",
        ]});
      });
    },
    async applyStoreState({plus, adFree, creditGrants}) {
      await db.runTransaction(async (tx) => {
        const ledger = activeLedger((await tx.get(ref)).data() || {}, clock());
        ledger.plan = plus ? "plus" : "free";
        if (adFree) ledger.adFree = true;
        const processed = {...ledger.processedPurchases};
        for (const grant of creditGrants || []) {
          if (!grant || !grant.id || processed[grant.id]) continue;
          processed[grant.id] = true;
          ledger.topUpCredits += Number(grant.credits) || 0;
        }
        ledger.processedPurchases = processed;
        tx.set(ref, ledger, {mergeFields: [
          "month", "used", "topUpCredits", "holds", "plan", "adFree",
          "processedPurchases",
        ]});
      });
      return this.status();
    },
  };
}

module.exports = {aiCredits};
