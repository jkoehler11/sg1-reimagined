<script setup lang="ts">
const PATHS = {
  play: 'M7 4.5v15l12-7.5z', check: 'M5 12.5l4.5 4.5L19 7.5', cross: 'M6 6l12 12M18 6L6 18', min: 'M5 12h14', max: 'M6 6h12v12H6z', next: 'M9 5l7 7-7 7', back: 'M15 5l-7 7 7 7',
  folder: 'M3 6.5h6l2 2.5h10v9.5H3z', disk: 'M4 5h16v14H4zM4 14h16M8 17h.01', clock: 'M12 4a8 8 0 1 0 0 16 8 8 0 0 0 0-16zM12 8v4.5l3 2', warn: 'M12 4l9 16H3zM12 10v4.5M12 17.3v.01',
  trash: 'M5 7h14M9 7V4.5h6V7M7 7l1 12.5h8L17 7M10.5 10.5v6M13.5 10.5v6',
  picture: 'M4 5h16v14H4zM4 16l5-5 4 4 2.5-2.5L20 17', chip: 'M7 7h10v10H7zM10 3v4M14 3v4M10 17v4M14 17v4M3 10h4M3 14h4M17 10h4M17 14h4', stop: 'M7 7h10v10H7z', archive: 'M4 5h16v4H4zM5.5 9v10h13V9M10 12.5h4',
}
defineProps<{ name: keyof typeof PATHS }>()
</script>

<template>
  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
    <path :d="PATHS[name]" :fill="name === 'play' || name === 'stop' ? 'currentColor' : 'none'" />
  </svg>
</template>

<style scoped>svg { flex: none; display: block; }</style>
