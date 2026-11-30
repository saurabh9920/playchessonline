import { db } from '../store/db.js';
import { CONFIG } from '../config.js';

export const FREE_FALLBACK_ENTITLEMENTS = Object.freeze({
  dailyReviews: 1,
  aiCoachQueriesPerDay: 2,
  puzzleRushLimit: 1,
});

// Daily usage counters keyed by `${userId}:${feature}:${YYYY-MM-DD}`
const dailyUsage = new Map();

export function isSubscriptionEnforced() {
  if (typeof db.data.platformConfig?.subscriptionEnabled === 'boolean') {
    return db.data.platformConfig.subscriptionEnabled;
  }
  return CONFIG.SUBSCRIPTION_ENFORCEMENT;
}

export async function getUserSubscription(userId) {
  if (!userId) {
    return { planId: 'plan-free', status: 'active', entitlements: FREE_FALLBACK_ENTITLEMENTS };
  }
  const res = await db.query('SELECT * FROM subscriptions WHERE user_id = $1', [userId]);
  if (res.rows[0]) {
    const row = res.rows[0];
    return {
      id: row.id,
      userId: row.user_id,
      planId: row.plan_id,
      provider: row.provider,
      status: row.status,
      priceMinor: Number(row.price_minor || 0),
      currency: row.currency,
      entitlements: row.entitlements || FREE_FALLBACK_ENTITLEMENTS,
      currentPeriodStart: row.current_period_start,
      currentPeriodEnd: row.current_period_end,
      cancelledAt: row.cancelled_at,
    };
  }
  return { planId: 'plan-free', status: 'active', entitlements: FREE_FALLBACK_ENTITLEMENTS };
}

/**
 * Optional subscription quota guard.
 * When `subscriptionEnabled` is false (default), all requests pass with unlimited entitlement.
 * @param {'dailyReviews' | 'aiCoachQueriesPerDay' | 'puzzleRushLimit'} entitlementKey
 */
export function optionalEntitlement(entitlementKey) {
  return async (req, res, next) => {
    if (!isSubscriptionEnforced()) {
      req.entitlement = { enforced: false, remaining: -1 };
      return next();
    }

    const userId = req.user?.id || `anon:${req.ip || 'local'}`;
    const sub = await getUserSubscription(req.user?.id);
    const limit = sub.status === 'active' ? Number(sub.entitlements?.[entitlementKey] ?? 1) : 1;

    if (limit === -1) {
      req.entitlement = { enforced: true, planId: sub.planId, remaining: -1 };
      return next();
    }

    const today = new Date().toISOString().slice(0, 10);
    const key = `${userId}:${entitlementKey}:${today}`;
    const used = dailyUsage.get(key) || 0;

    if (used >= limit) {
      return res.status(402).json({
        error: `Daily quota reached for ${entitlementKey} on ${sub.planId}. Upgrade your plan or disable subscription enforcement.`,
        code: 'QUOTA_EXCEEDED',
        planId: sub.planId,
        limit,
        used,
      });
    }

    dailyUsage.set(key, used + 1);
    req.entitlement = { enforced: true, planId: sub.planId, remaining: limit - (used + 1) };
    return next();
  };
}
