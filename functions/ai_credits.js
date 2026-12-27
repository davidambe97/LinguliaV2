const {randomUUID} = require("node:crypto");
const {HttpsError} = require("firebase-functions/v2/https");

// Longer than the callable timeout. A terminated invocation cannot hold a
// credit indefinitely, even if its catch/finally never got to run.
const HOLD_MS = 5 * 60 * 1000;
const FREE_SIGNUP = 50;
const FREE_MONTHLY = 10;
const PLUS_MONTHLY = 100;
const LEDGER_FIELDS = [
  "month", "used", "topUpCredits", "holds", "plan", "adFree", "signupMonth",
];

/**
 * @param {number} now Current time in milliseconds.
 * @return {string} UTC billing month.
 */
function monthOf(now) {
  return new Date(now).toISOString().slice(0, 7);
}

/**
 * @param {object} ledger Active ledger.
 * @return {number} Included credits for the current plan and month.
 */
function includedAllowance(ledger) {
  if (ledger.plan === "plus") return PLUS_MONTHLY;
  return ledger.signupMonth === ledger.month ? FREE_SIGNUP : FREE_MONTHLY;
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
    signupMonth: data.signupMonth || month,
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
  const included = includedAllowance(ledger);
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
 * Free users receive 50 included credits in their signup UTC month, then 10
 * included credits each later UTC month. Plus stays at 100 included credits
 * each UTC month. Included credits reset on the first of each UTC month;
 * purchased top-ups carry over and are consumed after the included credits.
 * @param {object} db Firestore Admin SDK.
 * @param {string} uid Authenticated user's ID.
 * @param {function(): number} clock Clock, injectable in tests.
 * @return {object} Status and one-credit reservation operations.
 */
function aiCredits(db, uid, clock = Date.now) {
  const ref = db.collection("users").doc(uid).collection("_server")
      .doc("ai_billing");

  /**
   * @param {object} tx Firestore transaction.
   * @param {number} now Current time in milliseconds.
   * @return {Promise<object>} Active ledger, creating signupMonth if needed.
   */
  async function loadLedger(tx, now) {
    const data = (await tx.get(ref)).data() || {};
    const ledger = activeLedger(data, now);
    if (!data.signupMonth) {
      tx.set(ref, ledger, {mergeFields: LEDGER_FIELDS});
    }
    return ledger;
  }

  return {
    async status() {
      await db.runTransaction(async (tx) => {
        await loadLedger(tx, clock());
      });
      const snap = await ref.get();
      return balance(activeLedger(snap.data() || {}, clock()));
    },
    async reserve() {
      const id = randomUUID();
      await db.runTransaction(async (tx) => {
        const now = clock();
        const ledger = await loadLedger(tx, now);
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
        tx.set(ref, ledger, {mergeFields: LEDGER_FIELDS});
      });
      return id;
    },
    async settle(id, success) {
      await db.runTransaction(async (tx) => {
        const ledger = await loadLedger(tx, clock());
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
        tx.set(ref, ledger, {mergeFields: LEDGER_FIELDS});
      });
    },
    async applyStoreState({plus, adFree, creditGrants}) {
      await db.runTransaction(async (tx) => {
        const ledger = await loadLedger(tx, clock());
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
          ...LEDGER_FIELDS, "processedPurchases",
        ]});
      });
      return this.status();
    },
  };
}

module.exports = {aiCredits};
