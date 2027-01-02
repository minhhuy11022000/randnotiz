import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

export default defineConfig({
  plugins: [react()],
  // AnkiConnect trusts localhost, and Supabase only sends the sign-in link back to an address
  // on its list. So the address must not change when the port is taken.
  server: { host: 'localhost', port: 5173, strictPort: true, open: true },
})
