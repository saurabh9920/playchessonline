import React from 'react';
import { AdminStats } from '@/lib/api';

interface OverviewTabProps {
  stats: AdminStats;
}

export function OverviewTab({ stats }: OverviewTabProps) {
  const cards = [
    { label: 'Total Users', value: stats.totalUsers, sub: `${stats.activePlayers} active` },
    { label: 'Live Games', value: stats.liveGamesCount, sub: `${stats.queueCount} in queue` },
    { label: 'Completed Games', value: stats.totalGames, sub: `Avg Rapid Elo: ${stats.avgRapidElo}` },
    { label: 'Open Reports', value: stats.openReports, sub: `${stats.totalPuzzles} puzzles` },
  ];

  return (
    <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
      {cards.map((card) => (
        <div
          key={card.label}
          className="rounded-xl border border-chess-border bg-chess-panel p-5"
        >
          <div className="text-xs font-semibold uppercase text-chess-muted">{card.label}</div>
          <div className="mt-2 text-3xl font-bold text-white">{card.value}</div>
          <div className="mt-1 text-xs text-chess-green">{card.sub}</div>
        </div>
      ))}
    </div>
  );
}

