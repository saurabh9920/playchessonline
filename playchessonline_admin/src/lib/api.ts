const API_BASE = process.env.NEXT_PUBLIC_API_URL || 'https://playchessonline-server.onrender.com';

export interface AdminUser {
  id: string;
  username: string;
  email: string;
  role: string;
  country: string;
  avatar: string;
  ratings: {
    bullet: number;
    blitz: number;
    rapid: number;
    classical: number;
    puzzle: number;
  };
  stats: {
    wins: number;
    losses: number;
    draws: number;
    puzzlesSolved: number;
  };
  banned: boolean;
  createdAt: string;
}

export interface AdminStats {
  totalUsers: number;
  activePlayers: number;
  bannedUsers: number;
  totalGames: number;
  liveGamesCount: number;
  queueCount: number;
  totalPuzzles: number;
  openReports: number;
  avgRapidElo: number;
}

export interface AdminPuzzle {
  id: string;
  title: string;
  theme: string;
  rating: number;
  fen: string;
  moves: string[];
  description: string;
  isDaily: boolean;
}

export interface AdminReport {
  id: string;
  reporterUsername: string;
  targetUserId: string;
  targetUsername: string;
  reason: string;
  status: 'open' | 'resolved' | 'dismissed';
  createdAt: string;
}

export interface AdminGame {
  id: string;
  whiteUsername: string;
  whiteRating: number;
  blackUsername: string;
  blackRating: number;
  timeControl: string;
  status: string;
  result?: string;
  termination?: string;
  movesCount?: number;
  createdAt: string;
}

async function request<T>(path: string, token: string, init?: RequestInit): Promise<T> {
  const res = await fetch(`${API_BASE}${path}`, {
    ...init,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...(init?.headers || {}),
    },
  });
  const data = await res.json();
  if (!res.ok) {
    throw new Error(data.error || 'Request failed');
  }
  return data as T;
}

export const adminApi = {
  login: (identifier: string, password: string) =>
    request<{ token: string; user: AdminUser }>('/api/auth/login', '', {
      method: 'POST',
      body: JSON.stringify({ identifier, password }),
    }),
  getStats: (token: string) => request<AdminStats>('/api/admin/stats', token),
  getUsers: (token: string) => request<{ users: AdminUser[] }>('/api/admin/users', token),
  updateUser: (token: string, id: string, patch: Partial<AdminUser>) =>
    request<{ user: AdminUser }>(`/api/admin/users/${id}`, token, {
      method: 'PATCH',
      body: JSON.stringify(patch),
    }),
  getGames: (token: string) =>
    request<{ liveGames: AdminGame[]; completedGames: AdminGame[] }>('/api/admin/games', token),
  terminateGame: (token: string, id: string) =>
    request<{ ok: boolean }>(`/api/admin/games/${id}/terminate`, token, { method: 'POST' }),
  getPuzzles: (token: string) => request<{ puzzles: AdminPuzzle[] }>('/api/admin/puzzles', token),
  createPuzzle: (token: string, puzzle: Omit<AdminPuzzle, 'id'>) =>
    request<{ puzzle: AdminPuzzle }>('/api/admin/puzzles', token, {
      method: 'POST',
      body: JSON.stringify(puzzle),
    }),
  deletePuzzle: (token: string, id: string) =>
    request<{ ok: boolean }>(`/api/admin/puzzles/${id}`, token, { method: 'DELETE' }),
  getReports: (token: string) => request<{ reports: AdminReport[] }>('/api/admin/reports', token),
  updateReport: (token: string, id: string, status: string) =>
    request<{ report: AdminReport }>(`/api/admin/reports/${id}`, token, {
      method: 'PATCH',
      body: JSON.stringify({ status }),
    }),
  getCourses: (token: string) =>
    request<{ courses: Array<{ id: string; title: string; description: string; category: string; difficulty: string }> }>('/api/learn/courses', token),
  createCourse: (token: string, payload: { title: string; description: string; category: string; difficulty: string }) =>
    request<{ course: unknown }>('/api/learn/courses', token, {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  getTournaments: (token: string) =>
    request<{ tournaments: Array<{ id: string; name: string; description: string; format: string; timeControl: string; status: string; maxPlayers: number }> }>('/api/tournaments', token),
  createTournament: (token: string, payload: { name: string; description: string; format: string; timeControl: string; maxPlayers: number }) =>
    request<{ tournament: unknown }>('/api/tournaments', token, {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  getBilling: (token: string) =>
    request<{ subscriptions: Array<{ id: string; user_id: string; plan_id: string; provider: string; status: string; price_minor: number; currency: string; current_period_start: string }>; totalRevenueMinor: number }>('/api/admin/billing', token),
  getConfig: (token: string) =>
    request<{ config: { maintenanceMode: boolean; allowRegistration: boolean; allowGuestPlay: boolean; stockfishDepth: number; glicko2Enabled: boolean; aiCoachEnabled: boolean } }>('/api/admin/config', token),
  updateConfig: (token: string, patch: Record<string, unknown>) =>
    request<{ config: { maintenanceMode: boolean; allowRegistration: boolean; allowGuestPlay: boolean; stockfishDepth: number; glicko2Enabled: boolean; aiCoachEnabled: boolean } }>('/api/admin/config', token, {
      method: 'PATCH',
      body: JSON.stringify(patch),
    }),
};

