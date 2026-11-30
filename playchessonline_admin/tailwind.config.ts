import type { Config } from 'tailwindcss';

const config: Config = {
  content: ['./src/**/*.{js,ts,jsx,tsx,mdx}'],
  theme: {
    extend: {
      colors: {
        chess: {
          bg: '#262421',
          panel: '#302E2B',
          card: '#211F1C',
          green: '#81B64C',
          greenHover: '#96C95E',
          border: '#3D3A36',
          muted: '#989795',
        },
      },
    },
  },
  plugins: [],
};
export default config;

