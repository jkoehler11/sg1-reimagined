import { createApp } from 'vue'
import App from './App.vue'
import '@fontsource-variable/inter'
import './style.css'

createApp(App).mount('#app')

// A page that is read again forgets where the setup is. So the web view's own menu with "Reload" is gone, and so are its keys.
addEventListener('contextmenu', (e) => e.preventDefault())
addEventListener('keydown', (e) => {
  if (e.key === 'F5' || e.key === 'BrowserRefresh' || ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'r')) e.preventDefault()
}, true)
