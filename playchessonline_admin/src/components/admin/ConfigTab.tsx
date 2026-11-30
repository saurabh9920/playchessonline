import React from 'react';

export interface PlatformConfig {
  maintenanceMode: boolean;
  allowRegistration: boolean;
  allowGuestPlay: boolean;
  stockfishDepth: number;
  glicko2Enabled: boolean;
  aiCoachEnabled: boolean;
}

interface ConfigTabProps {
  config: PlatformConfig;
  onUpdateConfig: (patch: Partial<PlatformConfig>) => Promise<void>;
}

export function ConfigTab({ config, onUpdateConfig }: ConfigTabProps) {
  const toggles: Array<{ key: keyof PlatformConfig; label: string; desc: string }> = [
    { key: 'allowRegistration', label: 'Allow New Registrations', desc: 'Enable public account sign-ups.' },
    { key: 'allowGuestPlay', label: 'Allow Guest Play', desc: 'Allow anonymous guest sessions for casual games.' },
    { key: 'glicko2Enabled', label: 'Glicko-2 Rating System', desc: 'Use Glicko-2 RD & volatility per time control.' },
    { key: 'aiCoachEnabled', label: 'AI Chess Coach', desc: 'Enable grounded AI explanations in Game Review.' },
    { key: 'maintenanceMode', label: 'Maintenance Mode', desc: 'Pause new matchmaking queues for scheduled maintenance.' },
  ];

  return (
    <div className="space-y-4 rounded-xl border border-chess-border bg-chess-panel p-6">
      <h2 className="text-lg font-semibold">Platform Feature Flags & Engine Settings</h2>
      <div className="divide-y divide-chess-border">
        {toggles.map((item) => {
          const val = Boolean(config[item.key]);
          return (
            <div key={item.key} className="flex items-center justify-between py-3">
              <div>
                <div className="text-sm font-medium">{item.label}</div>
                <div className="text-xs text-chess-muted">{item.desc}</div>
              </div>
              <button
                onClick={() => onUpdateConfig({ [item.key]: !val })}
                className={`rounded-lg px-4 py-1.5 text-xs font-semibold transition ${
                  val ? 'bg-chess-green text-black' : 'bg-chess-card text-chess-muted border border-chess-border'
                }`}
              >
                {val ? 'Enabled' : 'Disabled'}
              </button>
            </div>
          );
        })}
      </div>

      <div className="flex items-center justify-between border-t border-chess-border pt-4">
        <div>
          <div className="text-sm font-medium">Default Stockfish Analysis Depth</div>
          <div className="text-xs text-chess-muted">Target UCI search depth for background analysis jobs.</div>
        </div>
        <div className="flex items-center gap-2">
          {[8, 12, 16].map((d) => (
            <button
              key={d}
              onClick={() => onUpdateConfig({ stockfishDepth: d })}
              className={`rounded px-3 py-1 text-xs font-semibold ${
                config.stockfishDepth === d
                  ? 'bg-chess-green text-black'
                  : 'bg-chess-card text-chess-muted border border-chess-border'
              }`}
            >
              Depth {d}
            </button>
          ))}
        </div>
      </div>
    </div>
  );
}

