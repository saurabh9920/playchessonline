'use client';

import React, { useCallback, useEffect, useState } from 'react';
import {
  Activity,
  AlertTriangle,
  BookOpen,
  CreditCard,
  Crown,
  Gamepad2,
  LogOut,
  Puzzle,
  RefreshCw,
  Settings,
  Shield,
  Trophy,
  Users,
} from 'lucide-react';
import {
  adminApi,
  AdminGame,
  AdminPuzzle,
  AdminReport,
  AdminStats,
  AdminUser,
} from '@/lib/api';
import { OverviewTab } from '@/components/admin/OverviewTab';
import { UsersTab } from '@/components/admin/UsersTab';
import { GamesTab } from '@/components/admin/GamesTab';
import { PuzzlesTab } from '@/components/admin/PuzzlesTab';
import { ReportsTab } from '@/components/admin/ReportsTab';
import { AdminCourse, CoursesTab } from '@/components/admin/CoursesTab';
import { AdminTournament, TournamentsTab } from '@/components/admin/TournamentsTab';
import { AdminSubscription, BillingTab } from '@/components/admin/BillingTab';
import { ConfigTab, PlatformConfig } from '@/components/admin/ConfigTab';

type Tab = 'overview' | 'users' | 'games' | 'puzzles' | 'courses' | 'tournaments' | 'reports' | 'billing' | 'config';

export default function AdminDashboardPage() {
  const [token, setToken] = useState<string>('');
  const [adminUser, setAdminUser] = useState<AdminUser | null>(null);
  const [identifier, setIdentifier] = useState('');
  const [password, setPassword] = useState('');
  const [authError, setAuthError] = useState('');
  const [loading, setLoading] = useState(false);

  const [activeTab, setActiveTab] = useState<Tab>('overview');
  const [stats, setStats] = useState<AdminStats | null>(null);
  const [users, setUsers] = useState<AdminUser[]>([]);
  const [liveGames, setLiveGames] = useState<AdminGame[]>([]);
  const [completedGames, setCompletedGames] = useState<AdminGame[]>([]);
  const [puzzles, setPuzzles] = useState<AdminPuzzle[]>([]);
  const [reports, setReports] = useState<AdminReport[]>([]);
  const [courses, setCourses] = useState<AdminCourse[]>([]);
  const [tournaments, setTournaments] = useState<AdminTournament[]>([]);
  const [subscriptions, setSubscriptions] = useState<AdminSubscription[]>([]);
  const [totalRevenueMinor, setTotalRevenueMinor] = useState(0);
  const [platformConfig, setPlatformConfig] = useState<PlatformConfig>({
    maintenanceMode: false,
    allowRegistration: true,
    allowGuestPlay: true,
    stockfishDepth: 12,
    glicko2Enabled: true,
    aiCoachEnabled: true,
  });

  const loadAll = useCallback(async (authToken: string) => {
    if (!authToken) return;
    setLoading(true);
    try {
      const [s, u, g, p, r, c, t, b, cfg] = await Promise.all([
        adminApi.getStats(authToken),
        adminApi.getUsers(authToken),
        adminApi.getGames(authToken),
        adminApi.getPuzzles(authToken),
        adminApi.getReports(authToken),
        adminApi.getCourses(authToken),
        adminApi.getTournaments(authToken),
        adminApi.getBilling(authToken),
        adminApi.getConfig(authToken),
      ]);
      setStats(s);
      setUsers(u.users);
      setLiveGames(g.liveGames);
      setCompletedGames(g.completedGames);
      setPuzzles(p.puzzles);
      setReports(r.reports);
      setCourses(c.courses);
      setTournaments(t.tournaments);
      setSubscriptions(b.subscriptions);
      setTotalRevenueMinor(b.totalRevenueMinor);
      setPlatformConfig(cfg.config);
    } catch (err) {
      console.error(err);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    const saved = window.localStorage.getItem('playchess_admin_token');
    const savedUser = window.localStorage.getItem('playchess_admin_user');
    if (saved && savedUser) {
      setToken(saved);
      setAdminUser(JSON.parse(savedUser));
      loadAll(saved);
    }
  }, [loadAll]);

  async function handleLogin(e: React.FormEvent) {
    e.preventDefault();
    setAuthError('');
    try {
      const res = await adminApi.login(identifier, password);
      if (res.user.role !== 'admin') {
        setAuthError('Admin role required to access this dashboard.');
        return;
      }
      setToken(res.token);
      setAdminUser(res.user);
      window.localStorage.setItem('playchess_admin_token', res.token);
      window.localStorage.setItem('playchess_admin_user', JSON.stringify(res.user));
      await loadAll(res.token);
    } catch (err) {
      setAuthError(err instanceof Error ? err.message : 'Login failed');
    }
  }

  function handleLogout() {
    setToken('');
    setAdminUser(null);
    window.localStorage.removeItem('playchess_admin_token');
    window.localStorage.removeItem('playchess_admin_user');
  }

  async function toggleBan(user: AdminUser) {
    await adminApi.updateUser(token, user.id, { banned: !user.banned });
    await loadAll(token);
  }

  async function adjustRapidElo(user: AdminUser, delta: number) {
    await adminApi.updateUser(token, user.id, {
      ratings: { ...user.ratings, rapid: Math.max(100, user.ratings.rapid + delta) },
    });
    await loadAll(token);
  }

  async function handleTerminateGame(gameId: string) {
    await adminApi.terminateGame(token, gameId);
    await loadAll(token);
  }

  async function handleCreatePuzzle(payload: {
    title: string;
    theme: string;
    rating: number;
    fen: string;
    moves: string[];
    description: string;
    isDaily: boolean;
  }) {
    if (!payload.title || !payload.fen || payload.moves.length === 0) return;
    await adminApi.createPuzzle(token, payload);
    await loadAll(token);
  }

  async function handleDeletePuzzle(id: string) {
    await adminApi.deletePuzzle(token, id);
    await loadAll(token);
  }

  async function handleReportStatus(id: string, status: 'resolved' | 'dismissed') {
    await adminApi.updateReport(token, id, status);
    await loadAll(token);
  }

  async function handleCreateCourse(payload: {
    title: string;
    description: string;
    category: string;
    difficulty: string;
  }) {
    await adminApi.createCourse(token, payload);
    await loadAll(token);
  }

  async function handleCreateTournament(payload: {
    name: string;
    description: string;
    format: string;
    timeControl: string;
    maxPlayers: number;
  }) {
    await adminApi.createTournament(token, payload);
    await loadAll(token);
  }

  async function handleUpdateConfig(patch: Partial<PlatformConfig>) {
    const res = await adminApi.updateConfig(token, patch);
    setPlatformConfig(res.config);
  }

  if (!token || !adminUser) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-chess-bg p-4">
        <form
          onSubmit={handleLogin}
          className="w-full max-w-md rounded-xl border border-chess-border bg-chess-panel p-8 shadow-2xl"
        >
          <div className="mb-6 flex items-center gap-3">
            <div className="flex h-11 w-11 items-center justify-center rounded-lg bg-chess-green text-black">
              <Crown className="h-6 w-6" />
            </div>
            <div>
              <h1 className="text-xl font-bold">PlayChessOnline Admin</h1>
              <p className="text-xs text-chess-muted">Moderation, Analytics & Operations</p>
            </div>
          </div>

          {authError && (
            <div className="mb-4 rounded-lg border border-red-500/40 bg-red-500/10 p-3 text-sm text-red-300">
              {authError}
            </div>
          )}

          <label className="mb-1 block text-xs font-semibold uppercase text-chess-muted">
            Username or Email
          </label>
          <input
            value={identifier}
            onChange={(e) => setIdentifier(e.target.value)}
            className="mb-4 w-full rounded-lg border border-chess-border bg-chess-card px-3 py-2.5 text-sm outline-none focus:border-chess-green"
          />

          <label className="mb-1 block text-xs font-semibold uppercase text-chess-muted">
            Password
          </label>
          <input
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            className="mb-6 w-full rounded-lg border border-chess-border bg-chess-card px-3 py-2.5 text-sm outline-none focus:border-chess-green"
          />

          <button
            type="submit"
            className="w-full rounded-lg bg-chess-green py-2.5 font-semibold text-black transition hover:bg-chess-greenHover"
          >
            Sign In to Admin
          </button>
        </form>
      </div>
    );
  }

  return (
    <div className="flex min-h-screen bg-chess-bg text-white">
      <aside className="flex w-64 flex-col border-r border-chess-border bg-chess-card p-4">
        <div className="mb-8 flex items-center gap-3 px-2">
          <div className="flex h-9 w-9 items-center justify-center rounded-lg bg-chess-green text-black">
            <Crown className="h-5 w-5" />
          </div>
          <div>
            <div className="text-sm font-bold">PlayChessOnline</div>
            <div className="text-[11px] text-chess-muted">Admin Console</div>
          </div>
        </div>

        <nav className="flex-1 space-y-1">
          {[
            { id: 'overview', label: 'Overview', icon: Activity },
            { id: 'users', label: 'Players & Elo', icon: Users },
            { id: 'games', label: 'Live & Games', icon: Gamepad2 },
            { id: 'puzzles', label: 'Puzzles', icon: Puzzle },
            { id: 'courses', label: 'Courses', icon: BookOpen },
            { id: 'tournaments', label: 'Tournaments', icon: Trophy },
            { id: 'reports', label: 'Moderation', icon: AlertTriangle },
            { id: 'billing', label: 'Billing', icon: CreditCard },
            { id: 'config', label: 'Config', icon: Settings },
          ].map((item) => {
            const Icon = item.icon;
            const active = activeTab === item.id;
            return (
              <button
                key={item.id}
                onClick={() => setActiveTab(item.id as Tab)}
                className={`flex w-full items-center gap-3 rounded-lg px-3 py-2.5 text-sm font-medium transition ${
                  active
                    ? 'bg-chess-panel text-chess-green'
                    : 'text-chess-muted hover:bg-chess-panel/60 hover:text-white'
                }`}
              >
                <Icon className="h-4 w-4" />
                {item.label}
              </button>
            );
          })}
        </nav>

        <div className="border-t border-chess-border pt-4">
          <div className="mb-3 flex items-center gap-2 px-2 text-xs text-chess-muted">
            <Shield className="h-4 w-4 text-chess-green" />
            <span>Signed in as {adminUser.username}</span>
          </div>
          <button
            onClick={handleLogout}
            className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-xs font-medium text-red-400 hover:bg-red-500/10"
          >
            <LogOut className="h-4 w-4" />
            Sign Out
          </button>
        </div>
      </aside>

      <main className="flex-1 p-8">
        <div className="mb-8 flex items-center justify-between">
          <div>
            <h1 className="text-2xl font-bold capitalize">{activeTab}</h1>
            <p className="text-sm text-chess-muted">
              Real-time platform operations connected to PlayChessOnline Server
            </p>
          </div>
          <button
            onClick={() => loadAll(token)}
            className="flex items-center gap-2 rounded-lg border border-chess-border bg-chess-panel px-4 py-2 text-sm hover:border-chess-green"
          >
            <RefreshCw className={`h-4 w-4 ${loading ? 'animate-spin' : ''}`} />
            Refresh
          </button>
        </div>

        {activeTab === 'overview' && stats && <OverviewTab stats={stats} />}
        {activeTab === 'users' && (
          <UsersTab
            users={users}
            onAdjustRapidElo={adjustRapidElo}
            onToggleBan={toggleBan}
          />
        )}
        {activeTab === 'games' && (
          <GamesTab
            liveGames={liveGames}
            completedGames={completedGames}
            onTerminateGame={handleTerminateGame}
          />
        )}
        {activeTab === 'puzzles' && (
          <PuzzlesTab
            puzzles={puzzles}
            onCreatePuzzle={handleCreatePuzzle}
            onDeletePuzzle={handleDeletePuzzle}
          />
        )}
        {activeTab === 'courses' && (
          <CoursesTab courses={courses} onCreateCourse={handleCreateCourse} />
        )}
        {activeTab === 'tournaments' && (
          <TournamentsTab
            tournaments={tournaments}
            onCreateTournament={handleCreateTournament}
          />
        )}
        {activeTab === 'reports' && (
          <ReportsTab reports={reports} onUpdateStatus={handleReportStatus} />
        )}
        {activeTab === 'billing' && (
          <BillingTab subscriptions={subscriptions} totalRevenueMinor={totalRevenueMinor} />
        )}
        {activeTab === 'config' && (
          <ConfigTab config={platformConfig} onUpdateConfig={handleUpdateConfig} />
        )}
      </main>
    </div>
  );
}
