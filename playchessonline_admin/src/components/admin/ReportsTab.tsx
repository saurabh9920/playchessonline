import React from 'react';
import { AdminReport } from '@/lib/api';

interface ReportsTabProps {
  reports: AdminReport[];
  onUpdateStatus: (id: string, status: 'resolved' | 'dismissed') => void;
}

export function ReportsTab({ reports, onUpdateStatus }: ReportsTabProps) {
  return (
    <div className="space-y-3">
      {reports.map((r) => (
        <div
          key={r.id}
          className="flex items-center justify-between rounded-xl border border-chess-border bg-chess-panel p-4"
        >
          <div>
            <div className="font-semibold">
              Report against <span className="text-red-300">{r.targetUsername}</span>
            </div>
            <div className="text-sm text-chess-muted">
              By {r.reporterUsername}: &ldquo;{r.reason}&rdquo;
            </div>
          </div>
          <div className="flex items-center gap-2">
            <span className="rounded bg-chess-card px-2.5 py-1 text-xs uppercase text-chess-muted">
              {r.status}
            </span>
            {r.status === 'open' && (
              <>
                <button
                  onClick={() => onUpdateStatus(r.id, 'resolved')}
                  className="rounded bg-chess-green px-3 py-1 text-xs font-semibold text-black"
                >
                  Resolve
                </button>
                <button
                  onClick={() => onUpdateStatus(r.id, 'dismissed')}
                  className="rounded border border-chess-border px-3 py-1 text-xs text-chess-muted"
                >
                  Dismiss
                </button>
              </>
            )}
          </div>
        </div>
      ))}
    </div>
  );
}

