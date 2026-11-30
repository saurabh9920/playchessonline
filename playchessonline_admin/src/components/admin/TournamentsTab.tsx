import React, { useState } from 'react';
import { Plus, Trophy } from 'lucide-react';

export interface AdminTournament {
  id: string;
  name: string;
  description: string;
  format: string;
  timeControl: string;
  status: string;
  maxPlayers: number;
  participants?: Array<{ userId: string }>;
}

interface TournamentsTabProps {
  tournaments: AdminTournament[];
  onCreateTournament: (payload: {
    name: string;
    description: string;
    format: string;
    timeControl: string;
    maxPlayers: number;
  }) => Promise<void>;
}

export function TournamentsTab({ tournaments, onCreateTournament }: TournamentsTabProps) {
  const [name, setName] = useState('');
  const [description, setDescription] = useState('');
  const [format, setFormat] = useState('swiss');
  const [timeControl, setTimeControl] = useState('5+0');
  const [maxPlayers, setMaxPlayers] = useState('64');

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!name.trim()) return;
    await onCreateTournament({
      name: name.trim(),
      description: description.trim(),
      format,
      timeControl,
      maxPlayers: Number(maxPlayers) || 64,
    });
    setName('');
    setDescription('');
  }

  return (
    <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
      <form
        onSubmit={handleSubmit}
        className="rounded-xl border border-chess-border bg-chess-panel p-5 space-y-3"
      >
        <h2 className="flex items-center gap-2 text-lg font-semibold">
          <Plus className="h-4 w-4 text-chess-green" /> Create Tournament
        </h2>
        <input
          placeholder="Tournament Name"
          value={name}
          onChange={(e) => setName(e.target.value)}
          className="w-full rounded border border-chess-border bg-chess-card px-3 py-2 text-sm"
        />
        <div className="grid grid-cols-3 gap-2">
          <select
            value={format}
            onChange={(e) => setFormat(e.target.value)}
            className="rounded border border-chess-border bg-chess-card px-2 py-2 text-sm"
          >
            <option value="swiss">Swiss</option>
            <option value="arena">Arena</option>
          </select>
          <input
            placeholder="5+0"
            value={timeControl}
            onChange={(e) => setTimeControl(e.target.value)}
            className="rounded border border-chess-border bg-chess-card px-2 py-2 text-sm"
          />
          <input
            placeholder="Max"
            value={maxPlayers}
            onChange={(e) => setMaxPlayers(e.target.value)}
            className="rounded border border-chess-border bg-chess-card px-2 py-2 text-sm"
          />
        </div>
        <textarea
          placeholder="Rules / Description"
          value={description}
          onChange={(e) => setDescription(e.target.value)}
          className="w-full rounded border border-chess-border bg-chess-card px-3 py-2 text-sm"
        />
        <button
          type="submit"
          className="w-full rounded-lg bg-chess-green py-2 text-sm font-semibold text-black hover:bg-chess-greenHover"
        >
          Schedule Tournament
        </button>
      </form>

      <div className="lg:col-span-2 space-y-3">
        {tournaments.map((t) => (
          <div
            key={t.id}
            className="flex items-center justify-between rounded-xl border border-chess-border bg-chess-panel p-4"
          >
            <div>
              <div className="flex items-center gap-2 font-semibold">
                <Trophy className="h-4 w-4 text-chess-green" />
                {t.name}
              </div>
              <div className="mt-1 text-xs text-chess-muted">
                {t.format.toUpperCase()} • {t.timeControl} • {t.participants?.length ?? 0}/
                {t.maxPlayers} players
              </div>
            </div>
            <span className="rounded bg-chess-card px-2.5 py-1 text-xs uppercase text-chess-green">
              {t.status}
            </span>
          </div>
        ))}
      </div>
    </div>
  );
}

