module.exports = {
  apps: [
    {
      name: 'playchessonline-server',
      cwd: '../playchessonline_server',
      script: 'src/index.js',
      instances: 1,
      exec_mode: 'fork',
      env: {
        NODE_ENV: 'production',
        PORT: 4000,
      },
      max_memory_restart: '1G',
      out_file: '/var/log/playchessonline/server-out.log',
      error_file: '/var/log/playchessonline/server-err.log',
      merge_logs: true,
    },
  ],
};

