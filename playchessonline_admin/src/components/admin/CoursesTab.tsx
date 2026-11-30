import React, { useState } from 'react';
import { BookOpen, Plus } from 'lucide-react';

export interface AdminCourse {
  id: string;
  title: string;
  description: string;
  category: string;
  difficulty: string;
  lessons?: Array<{ id: string; title: string }>;
}

interface CoursesTabProps {
  courses: AdminCourse[];
  onCreateCourse: (payload: {
    title: string;
    description: string;
    category: string;
    difficulty: string;
  }) => Promise<void>;
}

export function CoursesTab({ courses, onCreateCourse }: CoursesTabProps) {
  const [title, setTitle] = useState('');
  const [description, setDescription] = useState('');
  const [category, setCategory] = useState('tactics');
  const [difficulty, setDifficulty] = useState('beginner');

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!title.trim()) return;
    await onCreateCourse({ title: title.trim(), description: description.trim(), category, difficulty });
    setTitle('');
    setDescription('');
  }

  return (
    <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
      <form
        onSubmit={handleSubmit}
        className="rounded-xl border border-chess-border bg-chess-panel p-5 space-y-3"
      >
        <h2 className="flex items-center gap-2 text-lg font-semibold">
          <Plus className="h-4 w-4 text-chess-green" /> Create Course
        </h2>
        <input
          placeholder="Course Title"
          value={title}
          onChange={(e) => setTitle(e.target.value)}
          className="w-full rounded border border-chess-border bg-chess-card px-3 py-2 text-sm"
        />
        <div className="grid grid-cols-2 gap-2">
          <select
            value={category}
            onChange={(e) => setCategory(e.target.value)}
            className="rounded border border-chess-border bg-chess-card px-3 py-2 text-sm"
          >
            <option value="tactics">Tactics</option>
            <option value="openings">Openings</option>
            <option value="middlegame">Middlegame</option>
            <option value="endgame">Endgame</option>
          </select>
          <select
            value={difficulty}
            onChange={(e) => setDifficulty(e.target.value)}
            className="rounded border border-chess-border bg-chess-card px-3 py-2 text-sm"
          >
            <option value="beginner">Beginner</option>
            <option value="intermediate">Intermediate</option>
            <option value="advanced">Advanced</option>
          </select>
        </div>
        <textarea
          placeholder="Course Description"
          value={description}
          onChange={(e) => setDescription(e.target.value)}
          className="w-full rounded border border-chess-border bg-chess-card px-3 py-2 text-sm"
        />
        <button
          type="submit"
          className="w-full rounded-lg bg-chess-green py-2 text-sm font-semibold text-black hover:bg-chess-greenHover"
        >
          Publish Course
        </button>
      </form>

      <div className="lg:col-span-2 space-y-3">
        {courses.map((c) => (
          <div
            key={c.id}
            className="flex items-center justify-between rounded-xl border border-chess-border bg-chess-panel p-4"
          >
            <div>
              <div className="flex items-center gap-2 font-semibold">
                <BookOpen className="h-4 w-4 text-chess-green" />
                {c.title}
              </div>
              <div className="mt-1 text-xs text-chess-muted">
                {c.category} • {c.difficulty} • {c.lessons?.length ?? 0} lessons
              </div>
              {c.description && <p className="mt-1 text-xs text-white/70">{c.description}</p>}
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

