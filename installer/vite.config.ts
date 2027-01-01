import vue from '@vitejs/plugin-vue'
import { defineConfig } from 'vite'

export default defineConfig({
  plugins: [vue()],
  clearScreen: false,
  server: { port: 1430, strictPort: true, host: true },
  build: { target: 'es2022', assetsInlineLimit: 0 },
})
