<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref } from 'vue'
import Icon from '../components/Icon.vue'
import { measure, setup } from '../setup'
import * as shell from '../shell'

const looking = ref(false)
const over = ref(false)
let here = true

async function take(path: string | null): Promise<void> {
  if (!path || looking.value || setup.unpacking !== null) return
  looking.value = true
  setup.problem = ''
  try { setup.game = await shell.lookGame(path) } catch (e) { setup.problem = String(e) }
  looking.value = false
}
async function where(): Promise<void> {
  const path = await shell.chooseFolder('Where the game is to stay', setup.home?.path ?? '')
  if (path) setup.home = await shell.lookHome(path)
}
onMounted(() => shell.dropped((p) => { if (here) void take(p) }, (yes) => { over.value = yes }))
onBeforeUnmount(() => { here = false })
</script>

<template>
  <section>
    <div class="head">
      <p class="eyebrow">Step 1 of 4</p>
      <h2>Your copy of the 2005 game</h2>
      <p>Take the archive just as you downloaded it, or a folder you unpacked yourself. Nothing in it is changed.</p>
    </div>

    <div class="panel drop" :class="{ over, good: setup.game?.ok }">
      <template v-if="setup.game">
        <p class="path"><Icon :name="setup.game.archive ? 'archive' : 'folder'" /><span :title="setup.game.path">{{ setup.game.path }}</span></p>
        <p v-if="setup.game.problem" class="bad" role="alert"><Icon name="warn" /> {{ setup.game.problem }}</p>
        <template v-else>
          <ul class="parts"><li v-for="[name, there] in setup.game.parts" :key="name" :class="{ there }"><Icon :name="there ? 'check' : 'cross'" /> {{ name }}</li></ul>
          <p v-if="!setup.game.ok" class="bad" role="alert"><Icon name="warn" /> This is not the whole 2005 game. The crossed out folders are missing.</p>
        </template>
      </template>
      <p v-else class="empty"><Icon name="archive" /> Drop the .7z, .zip or folder here, or choose it</p>
      <div class="row">
        <button type="button" class="btn" :class="{ primary: !setup.game?.ok }" :disabled="looking || setup.unpacking !== null" @click="shell.chooseArchive().then(take)"><span v-if="looking" class="spin" /><Icon v-else name="archive" /> Choose archive</button>
        <button type="button" class="btn" :disabled="looking || setup.unpacking !== null" @click="shell.chooseFolder('Folder of the 2005 game', setup.game?.archive ? '' : setup.game?.path ?? '').then(take)"><Icon name="folder" /> Choose folder</button>
      </div>
    </div>

    <div v-if="setup.home" class="panel home">
      <Icon name="disk" />
      <div><b>The new game goes to</b><span class="to" :title="setup.home.path">{{ setup.home.path }}</span></div>
      <span class="free">{{ Math.floor(setup.home.free) }} GB free</span>
      <button type="button" class="btn" :disabled="setup.unpacking !== null" @click="where">Change</button>
    </div>
    <p v-if="setup.home?.problem || setup.problem" class="bad" role="alert"><Icon name="warn" /> {{ setup.home?.problem || setup.problem }}</p>

    <div class="row end">
      <button type="button" class="btn ghost left" :disabled="setup.unpacking !== null" @click="setup.screen = 'welcome'"><Icon name="back" /> Back</button>
      <div v-if="setup.unpacking !== null" class="load" role="status"><span>Unpacking {{ Math.round(setup.unpacking * 100) }}%</span><div class="bar"><i :style="{ width: `${setup.unpacking * 100}%` }" /></div></div>
      <button type="button" class="btn primary" :disabled="!setup.game?.ok || !setup.home || Boolean(setup.home.problem) || setup.unpacking !== null" @click="measure">Continue <Icon name="next" /></button>
    </div>
  </section>
</template>

<style scoped>
section { width: 100%; max-width: 820px; justify-self: center; }
.drop { display: grid; gap: 16px; padding: 24px; border-style: dashed; border-color: var(--line-strong); transition: border-color .2s, box-shadow .2s; }
.drop.good { border-style: solid; }
.drop.over { border-color: var(--cyan); box-shadow: 0 0 0 4px rgba(52, 242, 232, .14); }
.path { display: flex; gap: 10px; align-items: center; min-width: 0; font: 500 14px var(--mono); user-select: text; }
.path span, .to { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.empty { display: flex; gap: 12px; align-items: center; justify-content: center; padding: 20px 0 14px; color: var(--muted); font-size: 16px; }
.parts { display: flex; flex-wrap: wrap; gap: 8px; margin: 0; padding: 0; list-style: none; }
.parts li { display: flex; gap: 6px; align-items: center; padding: 4px 12px 4px 8px; border-radius: 99px; font-size: 13px; color: var(--red); background: rgba(255, 122, 122, .1); text-decoration: line-through; }
.parts li.there { color: var(--green); background: rgba(85, 242, 164, .1); text-decoration: none; }
.parts svg { width: 15px; height: 15px; }
.home { display: flex; align-items: center; gap: 16px; margin: 14px 0; padding: 16px 24px; }
.home > svg { color: var(--cyan); }
.home div { display: grid; min-width: 0; flex: 1; }
.to { font: 500 13px var(--mono); color: var(--muted); user-select: text; }
.free { color: var(--muted); white-space: nowrap; }
.load { display: grid; gap: 7px; width: 240px; font-size: 13px; color: var(--muted); }
</style>
