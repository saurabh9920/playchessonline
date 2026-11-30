import React from 'react';
import { AdminUser } from '@/lib/api';

interface UsersTabProps {
  users: AdminUser[];
  onAdjustRapidElo: (user: AdminUser, delta: number) => void;
  onToggleBan: (user: AdminUser) => void;
}

export function UsersTab({ users, onAdjustRapidElo, onToggleBan }: UsersTabProps) {
  return (
    <div className="overflow-hidden rounded-xl border border-chess-border bg-chess-panel">
      <table className="w-full text-left text-sm">
        <thead className="border-b border-chess-border bg-chess-card text-xs uppercase text-chess-muted">
          <tr>
            <th className="px-4 py-3">Player</th>
            <th className="px-4 py-3">Role</th>
            <th className="px-4 py-3">Rapid / Blitz / Bullet</th>
            <th className="px-4 py-3">W / L / D</th>
            <th className="px-4 py-3">Status</th>
            <th className="px-4 py-3 text-right">Actions</th>
          </tr>
        </thead>
        <tbody className="divide-y divide-chess-border">
          {users.map((u) => (
            <tr key={u.id} className="hover:bg-chess-card/40">
              <td className="px-4 py-3">
                <div className="font-semibold">
                  {u.avatar} {u.username}
                </div>
                <div className="text-xs text-chess-muted">{u.email}</div>
              </td>
              <td className="px-4 py-3 capitalize">{u.role}</td>
              <td className="px-4 py-3 font-mono text-xs">
                {u.ratings.rapid} / {u.ratings.blitz} / {u.ratings.bullet}
              </td>
              <td className="px-4 py-3 text-xs">
                {u.stats.wins} / {u.stats.losses} / {u.stats.draws}
              </td>
              <td className="px-4 py-3">
                <span
                  className={`rounded-full px-2.5 py-0.5 text-xs font-medium ${
                    u.banned
                      ? 'bg-red-500/20 text-red-300'
                      : 'bg-chess-green/20 text-chess-green'
                  }`}
                >
                  {u.banned ? 'Banned' : 'Active'}
                </span>
              </td>
              <td className="px-4 py-3 text-right space-x-2">
                <button
                  onClick={() => onAdjustRapidElo(u, 25)}
                  className="rounded border border-chess-border px-2 py-1 text-xs hover:border-chess-green"
                >
                  +25 Elo
                </button>
                <button
                  onClick={() => onToggleBan(u)}
                  className={`rounded px-2.5 py-1 text-xs font-medium ${
                    u.banned
                      ? 'bg-chess-green text-black'
                      : 'bg-red-500/20 text-red-300 hover:bg-red-500/30'
                  }`}
                >
                  {u.banned ? 'Unban' : 'Ban'}
                </button>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

