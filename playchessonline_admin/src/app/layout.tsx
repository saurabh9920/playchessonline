import type { Metadata } from 'next';
import './globals.css';

export const metadata: Metadata = {
  title: 'PlayChessOnline Admin',
  description: 'Chess.com Clone Administration & Moderation Dashboard',
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body className="min-h-screen bg-chess-bg text-white antialiased">{children}</body>
    </html>
  );
}

