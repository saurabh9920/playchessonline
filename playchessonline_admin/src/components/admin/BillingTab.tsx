import React from 'react';

export interface AdminSubscription {
  id: string;
  user_id: string;
  plan_id: string;
  provider: string;
  status: string;
  price_minor: number;
  currency: string;
  current_period_start: string;
}

interface BillingTabProps {
  subscriptions: AdminSubscription[];
  totalRevenueMinor: number;
}

export function BillingTab({ subscriptions, totalRevenueMinor }: BillingTabProps) {
  return (
    <div className="space-y-6">
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <div className="rounded-xl border border-chess-border bg-chess-panel p-5">
          <div className="text-xs uppercase text-chess-muted">Total Recurring Revenue</div>
          <div className="mt-2 text-2xl font-bold text-chess-green">
            ${(totalRevenueMinor / 100).toFixed(2)}
          </div>
        </div>
        <div className="rounded-xl border border-chess-border bg-chess-panel p-5">
          <div className="text-xs uppercase text-chess-muted">Active Subscriptions</div>
          <div className="mt-2 text-2xl font-bold">{subscriptions.length}</div>
        </div>
        <div className="rounded-xl border border-chess-border bg-chess-panel p-5">
          <div className="text-xs uppercase text-chess-muted">Billing Providers</div>
          <div className="mt-2 text-sm text-chess-muted">Stripe, Apple IAP, Google Play</div>
        </div>
      </div>

      <div className="overflow-hidden rounded-xl border border-chess-border bg-chess-panel">
        <table className="w-full text-left text-sm">
          <thead className="border-b border-chess-border bg-chess-card text-xs uppercase text-chess-muted">
            <tr>
              <th className="px-4 py-3">User ID</th>
              <th className="px-4 py-3">Plan</th>
              <th className="px-4 py-3">Provider</th>
              <th className="px-4 py-3">Amount</th>
              <th className="px-4 py-3">Status</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-chess-border">
            {subscriptions.length === 0 ? (
              <tr>
                <td colSpan={5} className="px-4 py-6 text-center text-chess-muted">
                  No active paid subscriptions yet.
                </td>
              </tr>
            ) : (
              subscriptions.map((s) => (
                <tr key={s.id}>
                  <td className="px-4 py-3 font-mono text-xs">{s.user_id}</td>
                  <td className="px-4 py-3">{s.plan_id}</td>
                  <td className="px-4 py-3 capitalize">{s.provider}</td>
                  <td className="px-4 py-3">${(Number(s.price_minor || 0) / 100).toFixed(2)}</td>
                  <td className="px-4 py-3">
                    <span className="rounded bg-chess-green/20 px-2 py-0.5 text-xs text-chess-green">
                      {s.status}
                    </span>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}

