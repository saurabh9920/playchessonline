import React, { useState } from 'react';
import { Plus, Trash2 } from 'lucide-react';
import { AdminPuzzle } from '@/lib/api';

interface PuzzlesTabProps {
  puzzles: AdminPuzzle[];
  onCreatePuzzle: (payload: {
    title: string;
    theme: string;
    rating: number;
    fen: string;
    moves: string[];
    description: string;
    isDaily: boolean;
  }) => Promise<void>;
  onDeletePuzzle: (id: string) => void;
}

export function PuzzlesTab({ puzzles, onCreatePuzzle, onDeletePuzzle }: PuzzlesTabProps) {
  const [puzzleTitle, setPuzzleTitle] = useState('');
  const [puzzleTheme, setPuzzleTheme] = useState('Mate in 1');
  const [puzzleRating, setPuzzleRating] = useState('1200');
  const [puzzleFen, setPuzzleFen] = useState('6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1');
  const [puzzleMoves, setPuzzleMoves] = useState('d1d8');
  const [puzzleDesc, setPuzzleDesc] = useState('');
  const [puzzleDaily, setPuzzleDaily] = useState(false);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    await onCreatePuzzle({
      title: puzzleTitle,
      theme: puzzleTheme,
      rating: Number(puzzleRating) || 1200,
      fen: puzzleFen,
      moves: puzzleMoves
        .split(',')
        .map((m) => m.trim())
        .filter(Boolean),
      description: puzzleDesc,
      isDaily: puzzleDaily,
    });
    setPuzzleTitle('');
    setPuzzleDesc('');
  }

  return (
    <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
      <form
        onSubmit={handleSubmit}
        className="rounded-xl border border-chess-border bg-chess-panel p-5 space-y-3"
      >
        <h2 className="flex items-center gap-2 text-lg font-semibold">
          <Plus className="h-4 w-4 text-chess-green" /> Add Tactical Puzzle
        </h2>
        <input
          placeholder="Title (e.g. Back Rank Mate)"
          value={puzzleTitle}
          onChange={(e) => setPuzzleTitle(e.target.value)}
          className="w-full rounded border border-chess-border bg-chess-card px-3 py-2 text-sm"
        />
        <div className="grid grid-cols-2 gap-2">
          <input
            placeholder="Theme"
            value={puzzleTheme}
            onChange={(e) => setPuzzleTheme(e.target.value)}
            className="rounded border border-chess-border bg-chess-card px-3 py-2 text-sm"
          />
          <input
            placeholder="Rating"
            value={puzzleRating}
            onChange={(e) => setPuzzleRating(e.target.value)}
            className="rounded border border-chess-border bg-chess-card px-3 py-2 text-sm"
          />
        </div>
        <input
          placeholder="FEN"
          value={puzzleFen}
          onChange={(e) => setPuzzleFen(e.target.value)}
          className="w-full rounded border border-chess-border bg-chess-card px-3 py-2 font-mono text-xs"
        />
        <input
          placeholder="Solution UCI moves (comma separated, e.g. d1d8)"
          value={puzzleMoves}
          onChange={(e) => setPuzzleMoves(e.target.value)}
          className="w-full rounded border border-chess-border bg-chess-card px-3 py-2 font-mono text-xs"
        />
        <textarea
          placeholder="Description"
          value={puzzleDesc}
          onChange={(e) => setPuzzleDesc(e.target.value)}
          className="w-full rounded border border-chess-border bg-chess-card px-3 py-2 text-sm"
        />
        <label className="flex items-center gap-2 text-xs text-chess-muted">
          <input
            type="checkbox"
            checked={puzzleDaily}
            onChange={(e) => setPuzzleDaily(e.target.checked)}
          />
          Set as Daily Puzzle
        </label>
        <button
          type="submit"
          className="w-full rounded-lg bg-chess-green py-2 text-sm font-semibold text-black hover:bg-chess-greenHover"
        >
          Create Puzzle
        </button>
      </form>

      <div className="lg:col-span-2 space-y-3">
        {puzzles.map((p) => (
          <div
            key={p.id}
            className="flex items-center justify-between rounded-xl border border-chess-border bg-chess-panel p-4"
          >
            <div>
              <div className="flex items-center gap-2 font-semibold">
                {p.title}
                {p.isDaily && (
                  <span className="rounded bg-chess-green/20 px-2 py-0.5 text-[11px] text-chess-green">
                    Daily
                  </span>
                )}
              </div>
              <div className="text-xs text-chess-muted">
                {p.theme} • Rating {p.rating} • Moves: {p.moves.join(', ')}
              </div>
            </div>
            <button
              onClick={() => onDeletePuzzle(p.id)}
              className="rounded p-2 text-red-400 hover:bg-red-500/10"
              title="Delete puzzle"
            >
              <Trash2 className="h-4 w-4" />
            </button>
          </div>
        ))}
      </div>
    </div>
  );
}

