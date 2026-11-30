import React from 'react';
import { AdminGame } from '@/lib/api';

interface GamesTabProps {
  liveGames: AdminGame[];
  completedGames: AdminGame[];
  onTerminateGame: (gameId: string) => void;
}

export function GamesTab({ liveGames, completedGames, onTerminateGame }: GamesTabProps) {
  return (
    <div className="space-y-6">
      <div className="rounded-xl border border-chess-border bg-chess-panel p-5">
        <h2 className="mb-3 text-lg font-semibold">Live Matches ({liveGames.length})</h2>
        {liveGames.length === 0 ? (
          <p className="text-sm text-chess-muted">No active live matches right now.</p>
        ) : (
          <div className="space-y-2">
            {liveGames.map((g) => (
              <div
                key={g.id}
                className="flex items-center justify-between rounded-lg border border-chess-border bg-chess-card p-3 text-sm"
              >
                <div>
                  <span className="font-semibold">
                    {g.whiteUsername} ({g.whiteRating})
                  </span>{' '}
                  vs{' '}
                  <span className="font-semibold">
                    {g.blackUsername} ({g.blackRating})
                  </span>
                  <span className="ml-3 rounded bg-chess-panel px-2 py-0.5 text-xs text-chess-green">
                    {g.timeControl}
                  </span>
                </div>
                <button
                  onClick={() => onTerminateGame(g.id)}
                  className="rounded bg-red-500/20 px-3 py-1 text-xs font-medium text-red-300 hover:bg-red-500/30"
                >
                  Terminate
                </button>
              </div>
            ))}
          </div>
        )}
      </div>

      <div className="rounded-xl border border-chess-border bg-chess-panel p-5">
        <h2 className="mb-3 text-lg font-semibold">Recent Completed Games</h2>
        <div className="space-y-2">
          {completedGames.map((g) => (
            <div
              key={g.id}
              className="flex items-center justify-between rounded-lg border border-chess-border bg-chess-card p-3 text-sm"
            >
              <div>
                <span className="font-semibold">{g.whiteUsername}</span> vs{' '}
                <span className="font-semibold">{g.blackUsername}</span>
                <span className="ml-2 text-xs text-chess-muted">
                  ({g.timeControl} • {g.termination})
                </span>
              </div>
              <span className="font-mono font-bold text-chess-green">{g.result}</span>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}

