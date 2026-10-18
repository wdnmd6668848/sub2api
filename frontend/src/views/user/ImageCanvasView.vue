<template>
  <AppLayout>
    <div class="space-y-4">
      <section class="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h1 class="text-2xl font-bold text-gray-900 dark:text-white">{{ t('imageCanvas.title') }}</h1>
          <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">{{ t('imageCanvas.description') }}</p>
        </div>
        <div class="flex items-center gap-2">
          <button class="btn btn-secondary" type="button" @click="addNote"><Icon name="plus" size="sm" class="mr-1" />{{ t('imageCanvas.addNote') }}</button>
          <button class="btn btn-secondary" type="button" @click="resetCanvas"><Icon name="refresh" size="sm" class="mr-1" />{{ t('imageCanvas.reset') }}</button>
        </div>
      </section>
      <section ref="viewport" class="relative h-[calc(100vh-220px)] min-h-[520px] overflow-hidden rounded-xl border border-gray-200 bg-gray-100 dark:border-dark-700 dark:bg-dark-950" @pointerdown="startPan" @pointermove="pan" @pointerup="endPan" @pointercancel="endPan" @wheel.prevent="zoom">
        <div class="absolute inset-0 opacity-60" :style="{ backgroundPosition: `${offset.x}px ${offset.y}px`, backgroundSize: `${24 * scale}px ${24 * scale}px`, backgroundImage: 'radial-gradient(circle, rgba(100,116,139,.35) 1px, transparent 1px)' }" />
        <div class="absolute left-3 top-3 z-20 rounded-md bg-white/90 px-2 py-1 text-xs text-gray-600 shadow dark:bg-dark-800/90 dark:text-gray-300">{{ t('imageCanvas.hint') }} · {{ Math.round(scale * 100) }}%</div>
        <article v-for="node in nodes" :key="node.id" class="absolute z-10 w-64 select-none rounded-lg border border-gray-200 bg-white shadow-md dark:border-dark-700 dark:bg-dark-800" :style="{ transform: `translate(${offset.x + node.x * scale}px, ${offset.y + node.y * scale}px) scale(${scale})`, transformOrigin: 'top left' }" @pointerdown.stop="startNodeDrag($event, node)">
          <div class="flex items-center justify-between border-b border-gray-100 px-3 py-2 dark:border-dark-700">
            <span class="truncate text-xs font-semibold text-gray-700 dark:text-gray-200">{{ node.title }}</span>
            <button type="button" class="text-gray-400 hover:text-red-500" :title="t('imageCanvas.remove')" @click="removeNode(node.id)"><Icon name="x" size="sm" /></button>
          </div>
          <div class="p-3">
            <img v-if="node.src" :src="node.src" class="mb-2 max-h-40 w-full rounded object-contain bg-gray-100 dark:bg-dark-900" alt="" @dblclick="node.src && (previewSource = node.src)" />
            <textarea v-model="node.prompt" class="input min-h-20 w-full resize-y text-xs" :placeholder="t('imageCanvas.promptPlaceholder')" @input="persist" />
            <button class="btn btn-primary mt-2 w-full justify-center text-xs" type="button" :disabled="generatingId === node.id || !node.prompt.trim() || !selectedKeyId" @click="generateFromNode(node)">
              <Icon name="sparkles" size="sm" class="mr-1" />{{ generatingId === node.id ? t('imageCanvas.generating') : t('imageCanvas.generate') }}
            </button>
          </div>
        </article>
      </section>
    </div>
    <BaseDialog :show="Boolean(previewSource)" :title="t('imageCanvas.preview')" width="wide" @close="previewSource = ''">
      <div class="flex max-h-[75vh] items-center justify-center bg-gray-100 p-2 dark:bg-dark-900"><img :src="previewSource" class="max-h-[70vh] max-w-full object-contain" alt="" /></div>
    </BaseDialog>
  </AppLayout>
</template>

<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import AppLayout from '@/components/layout/AppLayout.vue'
import BaseDialog from '@/components/common/BaseDialog.vue'
import Icon from '@/components/icons/Icon.vue'
import { keysAPI } from '@/api'
import { buildGatewayUrl } from '@/api/client'
import type { ApiKey } from '@/types'
import { useAuthStore } from '@/stores/auth'

type CanvasNode = { id: string; title: string; x: number; y: number; prompt: string; src?: string }
const authStore = useAuthStore()
const storageKey = computed(() => `sub2api-image-canvas-v1:${authStore.user?.id ?? 'guest'}`)
const maxNodes = 12
const { t } = useI18n()
const nodes = ref<CanvasNode[]>([])
const keys = ref<ApiKey[]>([])
const selectedKeyId = ref('')
const selectedKey = () => keys.value.find((key) => String(key.id) === selectedKeyId.value)
const viewport = ref<HTMLElement | null>(null)
const offset = ref({ x: 80, y: 80 })
const scale = ref(1)
const panning = ref(false)
const panStart = ref({ x: 0, y: 0 })
const dragging = ref<{ node: CanvasNode; x: number; y: number } | null>(null)
const generatingId = ref('')
const previewSource = ref('')

function persist() {
  try {
    const lightweight = nodes.value.slice(0, maxNodes).map(({ id, title, x, y, prompt }) => ({ id, title, x, y, prompt }))
    localStorage.setItem(storageKey.value, JSON.stringify(lightweight))
  } catch { /* optional */ }
}
function newNodeId() {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') return crypto.randomUUID()
  return `canvas-${Date.now()}-${Math.random().toString(36).slice(2)}`
}
function addNote() {
  if (nodes.value.length >= maxNodes) return
  nodes.value.push({ id: newNodeId(), title: t('imageCanvas.newIdea'), x: (nodes.value.length % 3) * 300, y: Math.floor(nodes.value.length / 3) * 280, prompt: '' })
  persist()
}
function removeNode(id: string) { nodes.value = nodes.value.filter((node) => node.id !== id); persist() }
function resetCanvas() { nodes.value = []; addNote(); persist() }
function startPan(event: PointerEvent) { if (event.button !== 0 || dragging.value) return; panning.value = true; panStart.value = { x: event.clientX - offset.value.x, y: event.clientY - offset.value.y } }
function pan(event: PointerEvent) { if (panning.value) offset.value = { x: event.clientX - panStart.value.x, y: event.clientY - panStart.value.y }; if (dragging.value) { const node = dragging.value.node; node.x = (event.clientX - dragging.value.x - offset.value.x) / scale.value; node.y = (event.clientY - dragging.value.y - offset.value.y) / scale.value; persist() } }
function endPan() { panning.value = false; dragging.value = null }
function startNodeDrag(event: PointerEvent, node: CanvasNode) { if ((event.target as HTMLElement).closest('button,textarea')) return; dragging.value = { node, x: event.clientX - offset.value.x - node.x * scale.value, y: event.clientY - offset.value.y - node.y * scale.value } }
function zoom(event: WheelEvent) { const next = Math.min(1.5, Math.max(0.55, scale.value * (event.deltaY > 0 ? 0.9 : 1.1))); scale.value = Number(next.toFixed(2)) }
async function loadKeys() {
  try { const result = await keysAPI.list(1, 100, { status: 'active' }); keys.value = (result.items || []).filter((key) => (key.group?.name || '').startsWith('生图专用')); selectedKeyId.value = keys.value.length ? String(keys.value[0].id) : '' } catch { /* canvas remains usable without a key */ }
}
async function generateFromNode(node: CanvasNode) {
  const apiKey = selectedKey()?.key
  if (!apiKey || !node.prompt.trim()) return
  generatingId.value = node.id
  try {
    const response = await fetch(buildGatewayUrl('/v1/images/generations'), { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + apiKey }, body: JSON.stringify({ model: 'gpt-image-2', prompt: node.prompt.trim(), n: 1, output_format: 'png' }) })
    const payload = await response.json().catch(() => ({}))
    if (!response.ok) throw new Error(payload?.error?.message || 'generation failed')
    const item = payload.data?.[0]
    if (item?.url) node.src = item.url
    else if (item?.b64_json) node.src = 'data:image/png;base64,' + item.b64_json
    persist()
  } catch (error) { console.error('Canvas generation failed:', error) } finally { generatingId.value = '' }
}
onMounted(() => {
  try { const saved = JSON.parse(localStorage.getItem(storageKey.value) || '[]'); if (Array.isArray(saved)) nodes.value = saved.slice(0, maxNodes) } catch { /* optional */ }
  if (!nodes.value.length) addNote()
  loadKeys()
})
</script>
