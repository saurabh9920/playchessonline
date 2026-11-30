import { Router } from 'express';
import crypto from 'node:crypto';
import { v4 as uuidv4 } from 'uuid';
import { CONFIG } from '../config.js';
import { requireAuth } from '../middleware/auth.js';
import { getUserSubscription, isSubscriptionEnforced } from '../middleware/entitlements.js';
import { db } from '../store/db.js';

const router = Router();

function mapPlanRow(row) {
  return {
    id: row.id,
    name: row.name,
    billingInterval: row.billing_interval,
    priceMinor: Number(row.price_minor),
    currency: row.currency,
    entitlements: row.entitlements,
  };
}

router.get('/status', (_req, res) => {
  const enforced = isSubscriptionEnforced();
  res.json({
    subscriptionEnabled: enforced,
    mode: enforced ? 'enforced' : 'optional',
    message: enforced
      ? 'Subscription entitlements are enforced for premium quotas.'
      : 'Subscription model is optional; all features are unlocked without a paid plan.',
  });
});

router.get('/plans', async (_req, res) => {
  const r = await db.query('SELECT * FROM subscription_plans WHERE is_active = TRUE ORDER BY price_minor ASC');
  res.json({
    subscriptionEnabled: isSubscriptionEnforced(),
    plans: r.rows.map(mapPlanRow),
  });
});

router.get('/subscription', requireAuth, async (req, res) => {
  const sub = await getUserSubscription(req.user.id);
  res.json({
    subscriptionEnabled: isSubscriptionEnforced(),
    subscription: sub,
  });
});

router.post('/checkout', requireAuth, async (req, res) => {
  const { planId = 'plan-gold', provider = 'stripe' } = req.body || {};
  const planRes = await db.query('SELECT * FROM subscription_plans WHERE id = $1 AND is_active = TRUE', [planId]);
  if (!planRes.rows[0]) return res.status(404).json({ error: 'Plan not found' });
  const plan = mapPlanRow(planRes.rows[0]);

  const now = new Date();
  const periodEnd = new Date(now.getTime() + 30 * 86_400_000).toISOString();

  const subscription = {
    id: `sub-${uuidv4().slice(0, 8)}`,
    userId: req.user.id,
    planId: plan.id,
    provider,
    status: 'active',
    priceMinor: plan.priceMinor,
    currency: plan.currency,
    entitlements: plan.entitlements,
    currentPeriodStart: now.toISOString(),
    currentPeriodEnd: periodEnd,
    cancelledAt: null,
  };

  const payment = {
    id: `pay-${uuidv4().slice(0, 8)}`,
    userId: req.user.id,
    subscriptionId: subscription.id,
    provider,
    providerPaymentId: `pi_${uuidv4().slice(0, 12)}`,
    amountMinor: plan.priceMinor,
    currency: plan.currency,
    status: 'succeeded',
    createdAt: now.toISOString(),
  };

  await db.query(
    `INSERT INTO subscriptions (user_id, id, plan_id, provider, status, price_minor, currency, entitlements, current_period_start, current_period_end, cancelled_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8::jsonb,$9,$10,NULL)
     ON CONFLICT (user_id) DO UPDATE SET
       id = EXCLUDED.id,
       plan_id = EXCLUDED.plan_id,
       provider = EXCLUDED.provider,
       status = EXCLUDED.status,
       price_minor = EXCLUDED.price_minor,
       entitlements = EXCLUDED.entitlements,
       current_period_start = EXCLUDED.current_period_start,
       current_period_end = EXCLUDED.current_period_end,
       cancelled_at = NULL`,
    [
      subscription.userId,
      subscription.id,
      subscription.planId,
      subscription.provider,
      subscription.status,
      subscription.priceMinor,
      subscription.currency,
      JSON.stringify(subscription.entitlements),
      subscription.currentPeriodStart,
      subscription.currentPeriodEnd,
    ],
  );

  await db.query(
    `INSERT INTO payments (id, user_id, subscription_id, provider, provider_payment_id, amount_minor, currency, status, created_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9)`,
    [
      payment.id,
      payment.userId,
      payment.subscriptionId,
      payment.provider,
      payment.providerPaymentId,
      payment.amountMinor,
      payment.currency,
      payment.status,
      payment.createdAt,
    ],
  );

  res.status(201).json({ subscription, payment });
});

router.post('/cancel', requireAuth, async (req, res) => {
  const cancelledAt = new Date().toISOString();
  await db.query(
    `UPDATE subscriptions SET status = 'cancelled', cancelled_at = $1 WHERE user_id = $2`,
    [cancelledAt, req.user.id],
  );
  res.json({ ok: true, cancelledAt });
});

router.get('/payments', requireAuth, async (req, res) => {
  const r = await db.query(
    'SELECT * FROM payments WHERE user_id = $1 ORDER BY created_at DESC LIMIT 50',
    [req.user.id],
  );
  res.json({ payments: r.rows });
});

router.post('/webhooks/:provider', async (req, res) => {
  const { provider } = req.params;
  if (provider === 'stripe' && CONFIG.STRIPE_WEBHOOK_SECRET) {
    const sig = req.headers['stripe-signature'];
    const expected = crypto
      .createHmac('sha256', CONFIG.STRIPE_WEBHOOK_SECRET)
      .update(JSON.stringify(req.body || {}))
      .digest('hex');
    if (sig !== expected) {
      return res.status(401).json({ error: 'Invalid webhook signature' });
    }
  }

  const { eventId, userId, planId } = req.body || {};
  if (!eventId) return res.status(400).json({ error: 'eventId is required' });

  const idempotencyKey = `${provider}:${eventId}`;
  const existing = await db.query(
    'SELECT idempotency_key FROM payment_webhook_events WHERE idempotency_key = $1',
    [idempotencyKey],
  );
  if (existing.rows.length > 0) {
    return res.json({ ok: true, deduplicated: true });
  }

  await db.query(
    `INSERT INTO payment_webhook_events (idempotency_key, provider, event_id, payload)
     VALUES ($1,$2,$3,$4::jsonb)
     ON CONFLICT (idempotency_key) DO NOTHING`,
    [idempotencyKey, provider, eventId, JSON.stringify(req.body || {})],
  );

  if (userId && planId) {
    const planRes = await db.query('SELECT * FROM subscription_plans WHERE id = $1', [planId]);
    if (planRes.rows[0]) {
      const plan = mapPlanRow(planRes.rows[0]);
      await db.query(
        `INSERT INTO subscriptions (user_id, id, plan_id, provider, status, price_minor, currency, entitlements, current_period_start)
         VALUES ($1,$2,$3,$4,'active',$5,$6,$7::jsonb,NOW())
         ON CONFLICT (user_id) DO UPDATE SET
           plan_id = EXCLUDED.plan_id,
           status = EXCLUDED.status,
           entitlements = EXCLUDED.entitlements`,
        [userId, `sub-${uuidv4().slice(0, 8)}`, plan.id, provider, plan.priceMinor, plan.currency, JSON.stringify(plan.entitlements)],
      );
    }
  }

  res.json({ ok: true, deduplicated: false });
});

export default router;
