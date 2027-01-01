<script setup lang="ts">
/** The window: the game's pictures behind, the bar on top, one screen in the middle. */
import { computed, onMounted, ref } from 'vue'
import Backdrop from './components/Backdrop.vue'
import Icon from './components/Icon.vue'
import WindowBar from './components/WindowBar.vue'
import Build from './screens/Build.vue'
import Done from './screens/Done.vue'
import Folders from './screens/Folders.vue'
import Missions from './screens/Missions.vue'
import Quality from './screens/Quality.vue'
import Remove from './screens/Remove.vue'
import Welcome from './screens/Welcome.vue'
import { load, SCREENS, setup } from './setup'
import { SHOTS } from './shots'

const screens = { welcome: Welcome, folders: Folders, quality: Quality, missions: Missions, build: Build, done: Done, remove: Remove }
const shot = ref(0)
const backdrop = ref<InstanceType<typeof Backdrop> | null>(null)
const at = computed(() => SCREENS.indexOf(setup.screen))
const dim = computed(() => ({ welcome: 0, folders: 0.8, quality: 0.8, missions: 0.8, build: 0.12, done: 0.4, remove: 0.8 })[setup.screen])
const shown = computed(() => setup.screen === 'welcome' || setup.screen === 'build')

onMounted(async () => {
  await load()
  const begin = new URLSearchParams(location.search).get('at')
  if (begin === 'folders' || begin === 'remove') setup.screen = begin
  if (['quality', 'missions', 'build', 'done', 'failed'].includes(begin ?? '')) {
    const s = await import('./setup')
    await s.measure()
    if (begin === 'missions') setTimeout(() => { setup.screen = 'missions' }, 2500)
    else if (begin !== 'quality') await s.build()
  }
})
</script>

<template>
  <Backdrop ref="backdrop" :dim="dim" @shot="shot = $event" />
  <WindowBar />
  <main>
    <Transition name="slide" mode="out-in">
      <component :is="screens[setup.screen]" v-if="setup.loaded" :key="setup.screen" />
    </Transition>
  </main>
  <footer>
    <ol v-if="at >= 0" class="dots" :aria-label="`Step ${at + 1} of ${SCREENS.length}`"><li v-for="(s, n) in SCREENS" :key="s" :class="{ on: n === at, past: n < at }" /></ol>
    <!-- All of them lie in one place and are as wide as the longest. With one that came and went, the web view of Linux left the start of a longer text standing. -->
    <div v-if="shown" class="words">
      <p v-for="(s, n) in SHOTS" :key="s.file" :class="{ on: n === shot }" :aria-hidden="n !== shot"><Icon name="picture" /><span><b>{{ s.title }}</b> {{ s.text }}</span></p>
    </div>
    <div v-if="shown" class="picks">
      <button v-for="(s, n) in SHOTS" :key="s.file" type="button" :class="{ on: n === shot }" :aria-label="s.title" @click="backdrop?.go(n)" />
    </div>
  </footer>
</template>

<style scoped>
main { position: relative; flex: 1; min-height: 0; display: grid; padding: 0 clamp(28px, 5vw, 72px); overflow: hidden auto; }
main > :deep(*) { align-self: center; min-width: 0; }
footer { position: relative; display: flex; align-items: center; gap: 22px; height: 58px; padding: 0 clamp(28px, 5vw, 72px); flex: none; }
.dots { display: flex; gap: 8px; margin: 0 auto 0 0; padding: 0; list-style: none; }
.dots li { width: 8px; height: 8px; border-radius: 4px; background: color-mix(in srgb, var(--text) 22%, transparent); transition: width .3s, background .3s; }
.dots li.past { background: color-mix(in srgb, var(--cyan) 50%, transparent); }
.dots li.on { width: 26px; background: var(--cyan); }
.words { display: grid; min-width: 0; }
.words p { grid-area: 1 / 1; display: flex; align-items: center; justify-content: flex-end; gap: 9px; margin: 0; font-size: 13px; color: var(--muted); text-shadow: 0 1px 6px #000; opacity: 0; transition: opacity .25s; }
.words p.on { opacity: 1; transition-delay: .25s; }
.words b { color: var(--text); margin-right: 6px; }
.picks { display: flex; gap: 2px; }
.picks button { width: 18px; height: 22px; padding: 10px 2px; border: 0; background: none; cursor: pointer; }
.picks button::before { content: ''; display: block; height: 2px; border-radius: 2px; background: color-mix(in srgb, var(--text) 32%, transparent); }
.picks button.on::before, .picks button:hover::before { background: var(--text); }
@media (max-width: 1040px) { .words span { display: none; } }
</style>
