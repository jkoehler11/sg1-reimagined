<script setup lang="ts">
import { computed, ref } from 'vue'
import Icon from '../components/Icon.vue'
import { begun, installed, removable, setup } from '../setup'
import * as shell from '../shell'

const problem = ref('')
const numbers = (v?: string | null) => (v ?? '0').split('.').map(Number)
/** Whether this setup brings a newer game than the one that is there. That one updates itself, so it can also be newer than the setup. */
const older = computed(() => {
  const [a, b] = [numbers(setup.home?.version), numbers(setup.version)]
  const n = [0, 1, 2].find((i) => a[i] !== b[i])
  return installed.value && n !== undefined && a[n] < b[n]
})
const main = computed(() => (begun.value ? 'Go on building' : 'Install'))
async function play(): Promise<void> {
  try { await shell.play(setup.home!.path) } catch (e) { problem.value = String(e) }
}
</script>

<template>
  <section>
    <p class="eyebrow">{{ installed ? 'Installed on this computer' : 'A fan remake' }}</p>
    <h1><small>Stargate SG-1</small>Alliance <em>Reimagined</em></h1>
    <p class="lead">The cancelled game of 2005, rebuilt on your own computer out of your own copy, with new textures, faces, light and sound.</p>
    <div class="row">
      <button v-if="installed" type="button" class="btn primary big" @click="play"><Icon name="play" /> Play</button>
      <button type="button" class="btn big" :class="{ primary: !installed }" @click="setup.screen = 'folders'">{{ installed ? (older ? 'Update it' : setup.home?.due ? 'Build what the update changed' : 'Add missions or finer textures') : main }} <Icon name="next" /></button>
    </div>
    <button v-if="removable" type="button" class="btn ghost uninstall" @click="setup.problem = ''; setup.screen = 'remove'"><Icon name="trash" /> Uninstall</button>
    <p v-if="problem || setup.problem" class="bad" role="alert"><Icon name="warn" /> {{ problem || setup.problem }}</p>
    <ul v-if="!installed" class="needs">
      <li><Icon name="archive" /> The December 2005 build, as .7z, .zip or a folder</li>
      <li><Icon name="disk" /> 25 to 57 GB of free space while it builds</li>
      <li><Icon name="chip" /> 16 GB of memory, best with a Vulkan graphics card</li>
    </ul>
  </section>
</template>

<style scoped>
section { display: grid; gap: 22px; max-width: 620px; justify-items: start; }
h1 { font-size: clamp(46px, 6.4vw, 82px); line-height: .98; font-weight: 820; letter-spacing: -.045em; text-shadow: 0 4px 40px rgba(0, 0, 0, .6); }
h1 small { display: block; margin-bottom: 10px; font-size: .3em; font-weight: 600; letter-spacing: .02em; color: var(--muted); }
h1 em { display: block; padding-bottom: .16em; margin-bottom: -.16em; font-style: normal; background: linear-gradient(100deg, var(--cyan), #6cb8ff 70%); -webkit-background-clip: text; background-clip: text; color: transparent; }
.lead { font-size: 17px; color: #d5deea; max-width: 50ch; text-shadow: 0 1px 10px rgba(0, 0, 0, .8); }
.uninstall { margin-left: -20px; }
.needs { display: grid; gap: 8px; margin: 4px 0 0; padding: 0; list-style: none; color: var(--muted); font-size: 14px; }
.needs li { display: flex; gap: 10px; align-items: center; }
.needs svg { color: var(--cyan); }
</style>
