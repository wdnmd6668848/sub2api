<template>
  <AppLayout>
    <div class="video-studio-page space-y-6">
      <section class="studio-hero rounded-2xl border border-primary-100 bg-gradient-to-br from-primary-50 via-white to-sky-50 p-6 dark:border-dark-700 dark:from-dark-800 dark:via-dark-900 dark:to-slate-900 sm:p-8">
        <div class="max-w-3xl">
          <div class="mb-3 flex items-center gap-2 text-sm font-medium text-primary-600 dark:text-primary-300">
            <span class="inline-flex h-8 w-8 items-center justify-center rounded-lg bg-primary-600 text-white shadow-sm">
              <Icon name="play" size="sm" />
            </span>
            {{ t('videoStudio.eyebrow') }}
          </div>
          <h1 class="text-3xl font-bold tracking-tight text-gray-900 dark:text-white sm:text-4xl">{{ t('videoStudio.title') }}</h1>
          <p class="mt-3 max-w-2xl text-sm leading-6 text-gray-600 dark:text-gray-300 sm:text-base">{{ t('videoStudio.description') }}</p>
        </div>
      </section>

      <div class="grid grid-cols-1 gap-6 xl:grid-cols-[minmax(320px,390px)_minmax(0,1fr)]">
        <section class="rounded-2xl border border-gray-200 bg-white p-5 shadow-sm dark:border-dark-700 dark:bg-dark-800">
          <div class="mb-5 flex items-center justify-between">
            <div>
              <h2 class="text-base font-semibold text-gray-900 dark:text-white">{{ t('videoStudio.controls') }}</h2>
              <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">{{ t('videoStudio.controlsHint') }}</p>
            </div>
            <button class="btn btn-secondary px-2" :title="t('common.refresh')" :disabled="loadingKeys" @click="loadKeys">
              <Icon name="refresh" size="sm" :class="loadingKeys ? 'animate-spin' : ''" />
            </button>
          </div>

          <div class="space-y-4">
            <div>
              <label class="input-label" for="video-studio-key">{{ t('videoStudio.apiKey') }}</label>
              <select id="video-studio-key" v-model="selectedKeyId" class="input mt-1 w-full" :disabled="loadingKeys || !videoKeys.length">
                <option v-if="loadingKeys" value="">{{ t('videoStudio.loadingKeys') }}</option>
                <option v-else-if="!videoKeys.length" value="">{{ t('videoStudio.noKeys') }}</option>
                <option v-for="key in videoKeys" :key="key.id" :value="String(key.id)">{{ key.name }} · {{ maskKey(key.key) }}</option>
              </select>
              <p v-if="loadingKeys" class="mt-2 text-xs text-gray-500 dark:text-gray-400">{{ t('videoStudio.loadingKeysProgress', { progress: loadingKeysProgress }) }}</p>
            </div>

            <div v-if="!loadingKeys && !videoKeys.length" class="rounded-lg border border-primary-100 bg-primary-50/60 p-3 dark:border-primary-900/60 dark:bg-primary-900/10">
              <p class="text-xs leading-5 text-gray-600 dark:text-gray-300">
                {{ availableVideoGroup ? t('videoStudio.quickCreateKeyHint') : t('videoStudio.noAvailableVideoGroup') }}
              </p>
              <button
                v-if="availableVideoGroup"
                type="button"
                class="btn btn-secondary mt-3 w-full justify-center"
                :disabled="creatingQuickKey"
                @click="quickCreateKey"
              >
                <Icon :name="creatingQuickKey ? 'refresh' : 'key'" size="sm" :class="creatingQuickKey ? 'animate-spin' : ''" />
                {{ creatingQuickKey ? t('videoStudio.quickCreatingKeyProgress', { progress: quickKeyProgress }) : t('videoStudio.quickCreateKey') }}
              </button>
            </div>

            <div>
              <label class="input-label" for="video-studio-prompt">{{ t('videoStudio.prompt') }}</label>
              <textarea id="video-studio-prompt" v-model="prompt" class="input mt-1 min-h-32 w-full resize-y" maxlength="4000" :placeholder="t('videoStudio.promptPlaceholder')" />
              <div class="mt-1 text-right text-xs text-gray-400">{{ prompt.length }}/4000</div>
            </div>

            <div>
              <label class="input-label" for="video-studio-model">{{ t('videoStudio.model') }}</label>
              <select id="video-studio-model" v-model="model" class="input mt-1 w-full">
                <option v-for="option in modelOptions" :key="option.value" :value="option.value">{{ option.label }}</option>
              </select>
            </div>

            <div class="grid grid-cols-3 gap-3">
              <div>
                <label class="input-label" for="video-studio-duration">{{ t('videoStudio.duration') }}</label>
                <select id="video-studio-duration" v-model.number="duration" class="input mt-1 w-full">
                  <option v-for="seconds in durationOptions" :key="seconds" :value="seconds">{{ seconds }}s</option>
                </select>
              </div>
              <div>
                <label class="input-label" for="video-studio-resolution">{{ t('videoStudio.resolution') }}</label>
                <select id="video-studio-resolution" v-model="resolution" class="input mt-1 w-full">
                  <option value="480p">480p</option>
                  <option value="720p">720p</option>
                  <option value="1080p">1080p</option>
                </select>
              </div>
              <div>
                <label class="input-label" for="video-studio-aspect">{{ t('videoStudio.aspect') }}</label>
                <select id="video-studio-aspect" v-model="aspectRatio" class="input mt-1 w-full">
                  <option value="16:9">16:9</option>
                  <option value="9:16">9:16</option>
                  <option value="1:1">1:1</option>
                </select>
              </div>
            </div>

            <div v-if="selectedVideoGroup" class="border-y border-gray-100 py-3 dark:border-dark-700">
              <div class="flex items-start justify-between gap-3">
                <div>
                  <p class="text-sm font-medium text-gray-800 dark:text-gray-100">{{ t('videoStudio.resolutionPricing') }}</p>
                  <p class="mt-1 truncate text-xs text-gray-500 dark:text-gray-400">{{ t('videoStudio.selectedGroupPrice', { group: selectedVideoGroup.name }) }}</p>
                </div>
                <span class="shrink-0 text-xs text-gray-500 dark:text-gray-400">{{ model }}</span>
              </div>
              <div class="mt-3 grid grid-cols-3 gap-2">
                <div v-for="item in resolutionPrices" :key="item.resolution" class="min-w-0 border-l-2 px-2 py-1" :class="item.resolution === resolution ? 'border-primary-500 bg-primary-50/70 dark:bg-primary-900/20' : 'border-gray-200 dark:border-dark-600'">
                  <p class="text-xs font-medium text-gray-700 dark:text-gray-200">{{ item.resolution }}</p>
                  <p class="mt-1 truncate text-sm font-semibold text-gray-900 dark:text-white">{{ item.price == null ? t('videoStudio.priceNotConfigured') : formatVideoPrice(item.price) }}</p>
                  <p class="mt-0.5 text-[11px] text-gray-500 dark:text-gray-400">{{ t('videoStudio.perSecond') }}</p>
                </div>
              </div>
              <p class="mt-3 text-xs text-gray-600 dark:text-gray-300">{{ currentPrice == null ? t('videoStudio.estimateUnavailable') : t('videoStudio.estimatedTotal', { amount: formatVideoPrice(currentPrice * duration), duration }) }}</p>
            </div>

            <div>
              <label class="input-label" for="video-studio-reference">{{ t('videoStudio.referenceImage') }}</label>
              <input id="video-studio-reference" ref="referenceImageInput" class="sr-only" type="file" accept="image/png,image/jpeg,image/webp" @change="selectReferenceImage" />
              <div v-if="referenceImagePreview" class="mt-1 overflow-hidden rounded-lg border border-gray-200 bg-gray-50 dark:border-dark-700 dark:bg-dark-900">
                <div class="relative aspect-video overflow-hidden bg-gray-100 dark:bg-dark-700">
                  <img :src="referenceImagePreview" :alt="t('videoStudio.referenceImagePreview')" class="h-full w-full object-contain" />
                  <button type="button" class="btn btn-secondary absolute right-2 top-2 h-9 w-9 rounded-full p-0" :title="t('videoStudio.removeReferenceImage')" @click="clearReferenceImage">
                    <Icon name="x" size="sm" />
                  </button>
                </div>
                <div class="flex items-center justify-between gap-3 px-3 py-2 text-xs text-gray-500 dark:text-gray-400">
                  <span class="min-w-0 truncate">{{ referenceImage?.name }}</span>
                  <button type="button" class="shrink-0 font-medium text-primary-600 hover:text-primary-700 dark:text-primary-300 dark:hover:text-primary-200" @click="openReferenceImagePicker">{{ t('videoStudio.replaceReferenceImage') }}</button>
                </div>
              </div>
              <button v-else type="button" class="mt-1 flex min-h-28 w-full flex-col items-center justify-center rounded-lg border border-dashed border-gray-300 bg-gray-50 px-4 py-4 text-center transition-colors hover:border-primary-400 hover:bg-primary-50/50 dark:border-dark-600 dark:bg-dark-900/50 dark:hover:border-primary-500 dark:hover:bg-primary-900/10" @click="openReferenceImagePicker">
                <Icon name="upload" size="lg" class="mb-2 text-primary-600 dark:text-primary-300" />
                <span class="text-sm font-medium text-gray-800 dark:text-gray-200">{{ t('videoStudio.uploadReferenceImage') }}</span>
                <span class="mt-1 text-xs text-gray-500 dark:text-gray-400">{{ t('videoStudio.referenceImageHint') }}</span>
              </button>
            </div>

            <p v-if="errorMessage" class="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-600 dark:border-red-900/70 dark:bg-red-950/30 dark:text-red-300">{{ errorMessage }}</p>
            <button v-if="pendingTask && !generating" type="button" class="btn btn-secondary w-full justify-center" @click="resumePendingTask">
              <Icon name="refresh" size="sm" class="mr-1" />{{ t('videoStudio.continueChecking') }}
            </button>
            <button class="btn btn-primary w-full justify-center" :disabled="generating || !canGenerate" @click="generate">
              <Icon :name="generating ? 'refresh' : 'sparkles'" size="sm" :class="generating ? 'animate-spin' : ''" />
              {{ generating ? t('videoStudio.generationProgress', { label: progressLabel, progress: generationProgress }) : t('videoStudio.generate') }}
            </button>
            <p class="text-xs leading-5 text-gray-500 dark:text-gray-400">{{ t('videoStudio.billingHint') }}</p>
          </div>
        </section>

        <section class="min-h-[520px] rounded-2xl border border-gray-200 bg-gray-50/70 p-5 dark:border-dark-700 dark:bg-dark-900/60">
          <div class="mb-5 flex items-center justify-between gap-4">
            <div>
              <h2 class="text-base font-semibold text-gray-900 dark:text-white">{{ t('videoStudio.historyTitle') }}</h2>
              <p class="mt-1 text-xs text-amber-700 dark:text-amber-300">{{ t('videoStudio.historyHint') }}</p>
              <p v-if="taskId" class="mt-1 truncate text-xs text-gray-500 dark:text-gray-400">{{ t('videoStudio.taskStatus', { status: statusLabel }) }}</p>
            </div>
            <button v-if="videoHistory.length || taskId" class="btn btn-secondary px-2" :title="t('videoStudio.clear')" @click="clearResult">
              <Icon name="x" size="sm" />
            </button>
          </div>

          <div v-if="generating" class="flex min-h-[420px] flex-col items-center justify-center rounded-xl border border-dashed border-gray-300 px-6 text-center dark:border-dark-600">
            <Icon name="refresh" size="lg" class="animate-spin text-primary-600 dark:text-primary-300" />
            <p class="mt-4 text-sm font-medium text-gray-800 dark:text-gray-200">{{ t('videoStudio.generationProgress', { label: progressLabel, progress: generationProgress }) }}</p>
            <div class="mt-3 h-2 w-full max-w-xs overflow-hidden rounded-full bg-gray-200 dark:bg-dark-700"><div class="h-full rounded-full bg-primary-600 transition-[width] duration-500" :style="{ width: `${generationProgress}%` }" /></div>
            <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">{{ t('videoStudio.waitHint') }}</p>
          </div>
          <div v-else-if="videoHistory.length" class="grid gap-5 lg:grid-cols-2">
            <article v-for="item in videoHistory" :key="item.taskId" class="overflow-hidden rounded-xl border border-gray-200 bg-white shadow-sm dark:border-dark-700 dark:bg-dark-800">
              <video v-if="videoPreviewUrls[item.taskId]" controls playsinline class="aspect-video w-full bg-black" :src="videoPreviewUrls[item.taskId]" />
              <div v-else class="flex aspect-video flex-col items-center justify-center gap-3 bg-gray-950 px-6 text-center text-sm text-gray-300">
                <Icon v-if="isVideoPreviewLoading(item.taskId)" name="refresh" size="lg" class="animate-spin text-primary-300" />
                <Icon v-else name="play" size="lg" class="text-primary-300" />
                <p>{{ videoPreviewErrors[item.taskId] || t('videoStudio.previewProgress', { progress: videoPreviewProgress[item.taskId] || 0 }) }}</p>
                <div v-if="isVideoPreviewLoading(item.taskId)" class="h-1.5 w-full max-w-xs overflow-hidden rounded-full bg-gray-800"><div class="h-full rounded-full bg-primary-400 transition-[width] duration-300" :style="{ width: `${videoPreviewProgress[item.taskId] || 0}%` }" /></div>
                <button v-if="videoPreviewErrors[item.taskId]" type="button" class="btn btn-secondary" @click="loadVideoPreview(item)">
                  <Icon name="refresh" size="sm" />
                  {{ t('videoStudio.reloadVideo') }}
                </button>
              </div>
              <div class="flex items-center justify-between gap-3 p-3">
                <p class="min-w-0 truncate text-xs text-gray-500 dark:text-gray-400" :title="item.prompt">{{ item.prompt }}</p>
                <button type="button" class="btn btn-primary shrink-0" :disabled="isVideoDownloadLoading(item.taskId)" @click="downloadVideo(item)">
                  <Icon :name="isVideoDownloadLoading(item.taskId) ? 'refresh' : 'download'" size="sm" :class="isVideoDownloadLoading(item.taskId) ? 'animate-spin' : ''" />
                  {{ isVideoDownloadLoading(item.taskId) ? t('videoStudio.downloadProgress', { progress: videoDownloadProgress[item.taskId] || 0 }) : t('videoStudio.download') }}
                </button>
              </div>
            </article>
          </div>
          <div v-else class="flex min-h-[420px] items-center justify-center rounded-xl border border-dashed border-gray-300 px-6 text-center text-sm text-gray-500 dark:border-dark-600 dark:text-gray-400">
            {{ t('videoStudio.empty') }}
          </div>
        </section>
      </div>
    </div>

    <Teleport to="body">
      <div v-if="generating" class="fixed inset-0 z-50 flex items-center justify-center bg-gray-950/55 p-5 backdrop-blur-sm" role="alertdialog" aria-modal="true" aria-live="assertive">
        <div class="w-full max-w-md rounded-xl border border-primary-200 bg-white p-6 text-center shadow-2xl dark:border-primary-800 dark:bg-dark-800">
          <div class="mx-auto flex h-12 w-12 items-center justify-center rounded-full bg-primary-50 text-primary-600 dark:bg-primary-900/30 dark:text-primary-300">
            <Icon name="refresh" size="lg" class="animate-spin" />
          </div>
          <h2 class="mt-4 text-lg font-semibold text-gray-900 dark:text-white">{{ t('videoStudio.generationModalTitle') }}</h2>
          <p class="mt-3 text-sm leading-6 text-gray-600 dark:text-gray-300">{{ t('videoStudio.generationModalDescription') }}</p>
          <p class="mt-4 text-sm font-medium text-primary-600 dark:text-primary-300">{{ t('videoStudio.generationProgress', { label: progressLabel, progress: generationProgress }) }}</p>
          <div class="mt-3 h-2 w-full overflow-hidden rounded-full bg-primary-100 dark:bg-primary-950"><div class="h-full rounded-full bg-primary-600 transition-[width] duration-500" :style="{ width: `${generationProgress}%` }" /></div>
        </div>
      </div>
    </Teleport>
  </AppLayout>
</template>

<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import AppLayout from '@/components/layout/AppLayout.vue'
import { keysAPI, userGroupsAPI } from '@/api'
import { buildGatewayUrl } from '@/api/client'
import type { ApiKey, Group } from '@/types'
import { useAuthStore } from '@/stores/auth'

type VideoStatus = 'idle' | 'submitting' | 'queued' | 'rendering'
type VideoGroup = Group & {
  video_price_480p?: number | null
  video_price_720p?: number | null
  video_price_1080p?: number | null
  video_model_prices?: Record<string, Record<string, number>> | null
}

interface VideoHistoryItem {
  taskId: string
  sourceUrl: string
  prompt: string
  createdAt: number
}

type StoredVideoHistoryItem = Partial<VideoHistoryItem> & { videoUrl?: unknown }

const { t } = useI18n()
const authStore = useAuthStore()
const modelOptions = [
  { value: 'grok-imagine-video-1.5', label: 'grok-imagine-video-1.5' },
  { value: 'grok-imagine-video-1.5-preview', label: 'grok-imagine-video-1.5-preview' },
  { value: 'grok-imagine-video', label: 'grok-imagine-video' }
]
const durationOptions = [1, 5, 10, 15]
const supportedReferenceImageTypes = new Set(['image/png', 'image/jpeg', 'image/webp'])
const maxReferenceImageBytes = 20 * 1024 * 1024

const keys = ref<ApiKey[]>([])
const selectedKeyId = ref('')
const prompt = ref('')
const model = ref('grok-imagine-video-1.5')
const duration = ref(5)
const resolution = ref('480p')
const aspectRatio = ref('16:9')
const referenceImageInput = ref<HTMLInputElement | null>(null)
const referenceImage = ref<File | null>(null)
const referenceImagePreview = ref('')
const generating = ref(false)
const status = ref<VideoStatus>('idle')
const taskId = ref('')
const videoUrl = ref('')
const errorMessage = ref('')
const loadingKeys = ref(false)
const loadingKeysProgress = ref(0)
const availableVideoGroup = ref<VideoGroup | null>(null)
const creatingQuickKey = ref(false)
const quickKeyProgress = ref(0)
const videoHistory = ref<VideoHistoryItem[]>([])
const userStorageSuffix = String(authStore.user?.id || 'guest')
const videoHistoryStorageKey = `sub2api-video-studio-history-v2:${userStorageSuffix}`
const videoPendingStorageKey = `sub2api-video-studio-pending-v1:${userStorageSuffix}`
const videoPreviewUrls = ref<Record<string, string>>({})
const videoPreviewErrors = ref<Record<string, string>>({})
const videoPreviewLoadingIds = ref<string[]>([])
const videoPreviewProgress = ref<Record<string, number>>({})
const videoDownloadLoadingIds = ref<string[]>([])
const videoDownloadProgress = ref<Record<string, number>>({})
const generationProgress = ref(0)
const pendingTask = ref<{ requestID: string; prompt: string; model: string; duration: number; resolution: string; aspectRatio: string; createdAt: number } | null>(null)
let pollGenerationToken = 0

function isVideoGroup(group?: Group | null): group is VideoGroup {
  if (!group || group.platform !== 'grok') return false
  const groupName = group?.name?.trim() || ''
  const hasVideoName = groupName.includes('视频') || groupName.toLowerCase().includes('video')
  const videoGroup = group as VideoGroup
  const hasVideoPricing = videoGroup.video_price_480p != null || videoGroup.video_price_720p != null || videoGroup.video_price_1080p != null || Boolean(videoGroup.video_model_prices && Object.keys(videoGroup.video_model_prices).length)
  return hasVideoName || hasVideoPricing
}

const videoKeys = computed(() => keys.value.filter((key) => isVideoGroup(key.group)))
const selectedKey = computed(() => videoKeys.value.find((key) => String(key.id) === selectedKeyId.value))
const selectedVideoGroup = computed(() => selectedKey.value?.group as VideoGroup | undefined)
const canGenerate = computed(() => Boolean(prompt.value.trim() && selectedKeyId.value))
const resolutionPrices = computed(() => ['480p', '720p', '1080p'].map((tier) => ({
  resolution: tier,
  price: videoPriceFor(selectedVideoGroup.value, model.value, tier)
})))
const currentPrice = computed(() => videoPriceFor(selectedVideoGroup.value, model.value, resolution.value))
const progressLabel = computed(() => {
  if (status.value === 'submitting') return t('videoStudio.submitting')
  if (status.value === 'queued') return t('videoStudio.queued')
  return t('videoStudio.rendering')
})
const statusLabel = computed(() => {
  if (status.value === 'submitting') return t('videoStudio.submitting')
  if (status.value === 'queued') return t('videoStudio.queued')
  if (status.value === 'rendering') return t('videoStudio.rendering')
  return t('videoStudio.ready')
})

function maskKey(value?: string): string {
  return !value ? '--------' : value.length > 12 ? value.slice(0, 5) + '....' + value.slice(-4) : '--------'
}

function canonicalVideoPriceFamily(value: string): string {
  const modelName = value.trim().toLowerCase().replace(/^(xai|x-ai|grok)\//, '')
  if (modelName === 'grok-imagine-video-1.5-preview' || modelName === 'grok-video-1.5' || modelName.includes('video-1.5')) return 'grok-imagine-video-1.5'
  if (modelName === 'grok-imagine-video-preview' || modelName === 'grok-video' || modelName === 'grok-video-latest') return 'grok-imagine-video'
  return modelName
}

function normalizedVideoPrice(value: unknown): number | null {
  const numberValue = typeof value === 'number' ? value : Number(value)
  return Number.isFinite(numberValue) && numberValue >= 0 ? numberValue : null
}

function videoPriceFor(group: VideoGroup | undefined, selectedModel: string, tier: string): number | null {
  if (!group) return null
  const family = canonicalVideoPriceFamily(selectedModel)
  const modelPrices = group.video_model_prices || {}
  const direct = normalizedVideoPrice(modelPrices[family]?.[tier])
  if (direct != null) return direct
  for (const [configuredModel, tiers] of Object.entries(modelPrices)) {
    if (canonicalVideoPriceFamily(configuredModel) !== family) continue
    const price = normalizedVideoPrice(tiers?.[tier])
    if (price != null) return price
  }
  const legacyPrices: Record<string, unknown> = {
    '480p': group.video_price_480p,
    '720p': group.video_price_720p,
    '1080p': group.video_price_1080p
  }
  return normalizedVideoPrice(legacyPrices[tier])
}

function formatVideoPrice(value: number): string {
  return new Intl.NumberFormat('zh-CN', {
    style: 'currency',
    currency: 'USD',
    minimumFractionDigits: 2,
    maximumFractionDigits: 6
  }).format(value)
}

function updateTaskProgress(target: typeof videoPreviewProgress, id: string, progress: number) {
  target.value = { ...target.value, [id]: Math.max(0, Math.min(100, Math.round(progress))) }
}

function responseProgress(value: Record<string, any>, fallback: number): number {
  for (const candidate of [value.progress, value.progress_percent, value.percentage, value.percent]) {
    const progress = Number(candidate)
    if (!Number.isFinite(progress)) continue
    return Math.max(0, Math.min(100, Math.round(progress <= 1 ? progress * 100 : progress)))
  }
  return fallback
}

function releaseReferenceImagePreview() {
  if (referenceImagePreview.value) URL.revokeObjectURL(referenceImagePreview.value)
  referenceImagePreview.value = ''
}

function releaseVideoPreviewURLs() {
  Object.values(videoPreviewUrls.value).forEach((url) => URL.revokeObjectURL(url))
  videoPreviewUrls.value = {}
  videoPreviewErrors.value = {}
  videoPreviewProgress.value = {}
}

function isVideoPreviewLoading(id: string): boolean {
  return videoPreviewLoadingIds.value.includes(id)
}

function isVideoDownloadLoading(id: string): boolean {
  return videoDownloadLoadingIds.value.includes(id)
}

function addLoadingTask(tasks: typeof videoPreviewLoadingIds, id: string) {
  if (!tasks.value.includes(id)) tasks.value = [...tasks.value, id]
}

function removeLoadingTask(tasks: typeof videoPreviewLoadingIds, id: string) {
  tasks.value = tasks.value.filter((taskId) => taskId !== id)
}

function clearReferenceImage() {
  releaseReferenceImagePreview()
  referenceImage.value = null
  if (referenceImageInput.value) referenceImageInput.value.value = ''
}

function openReferenceImagePicker() {
  referenceImageInput.value?.click()
}

function selectReferenceImage(event: Event) {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return
  if (!supportedReferenceImageTypes.has(file.type)) {
    errorMessage.value = t('videoStudio.referenceImageTypeError')
    input.value = ''
    return
  }
  if (file.size > maxReferenceImageBytes) {
    errorMessage.value = t('videoStudio.referenceImageSizeError')
    input.value = ''
    return
  }
  errorMessage.value = ''
  releaseReferenceImagePreview()
  referenceImage.value = file
  referenceImagePreview.value = URL.createObjectURL(file)
}

async function fileToDataURL(file: File): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader()
    reader.onerror = () => reject(reader.error || new Error('Unable to read reference image'))
    reader.onload = () => typeof reader.result === 'string' ? resolve(reader.result) : reject(new Error('Unable to read reference image'))
    reader.readAsDataURL(file)
  })
}

async function loadKeys() {
  loadingKeys.value = true
  loadingKeysProgress.value = 8
  errorMessage.value = ''
  const availableGroupsPromise = userGroupsAPI.getAvailable().catch((error) => {
    console.warn('Failed to load available groups for video studio:', error)
    return [] as Group[]
  })
  try {
    const allKeys: ApiKey[] = []
    let page = 1
    let total = 0
    do {
      const response = await keysAPI.list(page, 100, { status: 'active' })
      allKeys.push(...(response.items || []))
      total = response.total || 0
      page += 1
      if (!response.items?.length) break
    } while (allKeys.length < total)
    keys.value = allKeys
    loadingKeysProgress.value = 65
    availableVideoGroup.value = (await availableGroupsPromise).find((group) => isVideoGroup(group)) || null
    loadingKeysProgress.value = 90
    if (!selectedKeyId.value && videoKeys.value.length) selectedKeyId.value = String(videoKeys.value[0].id)
    if (selectedKeyId.value && !videoKeys.value.some((key) => String(key.id) === selectedKeyId.value)) selectedKeyId.value = videoKeys.value.length ? String(videoKeys.value[0].id) : ''
  } catch (error) {
    console.error('Failed to load video studio API keys:', error)
    errorMessage.value = t('videoStudio.loadKeysError')
  } finally {
    loadingKeysProgress.value = 100
    loadingKeys.value = false
  }
}

async function quickCreateKey() {
  const group = availableVideoGroup.value
  if (!group || creatingQuickKey.value) return

  creatingQuickKey.value = true
  quickKeyProgress.value = 15
  errorMessage.value = ''
  try {
    const created = await keysAPI.create(t('videoStudio.quickKeyName'), group.id)
    quickKeyProgress.value = 85
    const keyWithGroup = { ...created, group: created.group || group } as ApiKey
    keys.value.unshift(keyWithGroup)
    selectedKeyId.value = String(keyWithGroup.id)
  } catch (error) {
    console.error('Failed to create a video studio API key:', error)
    errorMessage.value = t('videoStudio.quickCreateKeyError')
  } finally {
    quickKeyProgress.value = 100
    creatingQuickKey.value = false
  }
}

function loadVideoHistory() {
  try {
    const stored = JSON.parse(localStorage.getItem(videoHistoryStorageKey) || '[]') as unknown
    if (!Array.isArray(stored)) return
    videoHistory.value = (stored as StoredVideoHistoryItem[])
      .filter((item): item is StoredVideoHistoryItem & { taskId: string; prompt: string } => Boolean(item && typeof item.taskId === 'string' && typeof (item.sourceUrl || item.videoUrl) === 'string' && typeof item.prompt === 'string'))
      .map((item) => ({
        taskId: item.taskId,
        sourceUrl: buildGatewayUrl(`/v1/videos/${encodeURIComponent(item.taskId)}/content`),
        prompt: item.prompt,
        createdAt: typeof item.createdAt === 'number' ? item.createdAt : Date.now()
      }))
      .slice(0, 2)
  } catch (error) {
    console.warn('Failed to read video studio history:', error)
  }
}

function saveVideoHistory() {
  try {
    localStorage.setItem(videoHistoryStorageKey, JSON.stringify(videoHistory.value.slice(0, 2)))
  } catch (error) {
    console.warn('Failed to save video studio history:', error)
  }
}

function savePendingTask(value: NonNullable<typeof pendingTask.value>) {
  pendingTask.value = value
  try { localStorage.setItem(videoPendingStorageKey, JSON.stringify(value)) } catch (error) { console.warn('Failed to save pending video task:', error) }
}

function clearPendingTask() {
  pendingTask.value = null
  try { localStorage.removeItem(videoPendingStorageKey) } catch { /* optional */ }
}

function loadPendingTask() {
  try {
    const parsed = JSON.parse(localStorage.getItem(videoPendingStorageKey) || 'null')
    if (parsed && typeof parsed.requestID === 'string' && parsed.requestID.length <= 200) pendingTask.value = parsed
  } catch (error) {
    console.warn('Failed to read pending video task:', error)
  }
}

function rememberVideoResult(requestID: string, resultURL: string) {
  videoHistory.value = [
    { taskId: requestID, sourceUrl: resultURL, prompt: prompt.value.trim(), createdAt: Date.now() },
    ...videoHistory.value.filter((item) => item.taskId !== requestID)
  ].slice(0, 2)
  saveVideoHistory()
  void pruneCachedVideos(videoHistory.value.map((item) => item.taskId))
}

async function readJSON(response: Response): Promise<Record<string, any>> {
  try {
    return await response.json()
  } catch {
    return {}
  }
}

function videoResultURL(_payload: Record<string, any>, requestID: string): string {
  return buildGatewayUrl(`/v1/videos/${requestID}/content`)
}

const videoCacheDBName = 'sub2api-video-studio'
const videoCacheStoreName = 'videos'

function openVideoCache(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open(videoCacheDBName, 1)
    request.onupgradeneeded = () => {
      const db = request.result
      if (!db.objectStoreNames.contains(videoCacheStoreName)) {
        db.createObjectStore(videoCacheStoreName, { keyPath: 'taskId' })
      }
    }
    request.onsuccess = () => resolve(request.result)
    request.onerror = () => reject(request.error || new Error('Failed to open video cache'))
  })
}

async function readCachedVideoBlob(taskId: string): Promise<Blob | null> {
  try {
    const db = await openVideoCache()
    return await new Promise((resolve, reject) => {
      const request = db.transaction(videoCacheStoreName, 'readonly').objectStore(videoCacheStoreName).get(taskId)
      request.onsuccess = () => {
        const row = request.result as { blob?: Blob; mediaType?: string } | undefined
        if (!row?.blob || !row.blob.size) {
          resolve(null)
          return
        }
        resolve(row.blob.type ? row.blob : new Blob([row.blob], { type: row.mediaType || 'video/mp4' }))
      }
      request.onerror = () => reject(request.error)
    })
  } catch (error) {
    console.warn('Failed to read cached video blob:', error)
    return null
  }
}

async function writeCachedVideoBlob(taskId: string, blob: Blob): Promise<void> {
  try {
    const db = await openVideoCache()
    await new Promise<void>((resolve, reject) => {
      const tx = db.transaction(videoCacheStoreName, 'readwrite')
      tx.oncomplete = () => resolve()
      tx.onerror = () => reject(tx.error)
      tx.objectStore(videoCacheStoreName).put({
        taskId,
        blob,
        mediaType: blob.type || 'video/mp4',
        savedAt: Date.now()
      })
    })
  } catch (error) {
    console.warn('Failed to cache video blob:', error)
  }
}

async function pruneCachedVideos(keepTaskIds: string[]): Promise<void> {
  try {
    const keep = new Set(keepTaskIds)
    const db = await openVideoCache()
    await new Promise<void>((resolve, reject) => {
      const tx = db.transaction(videoCacheStoreName, 'readwrite')
      const store = tx.objectStore(videoCacheStoreName)
      const request = store.getAllKeys()
      request.onsuccess = () => {
        for (const key of request.result) {
          if (!keep.has(String(key))) store.delete(key)
        }
      }
      tx.oncomplete = () => resolve()
      tx.onerror = () => reject(tx.error)
    })
  } catch (error) {
    console.warn('Failed to prune video cache:', error)
  }
}

function describeVideoFetchError(status: number, payload: Record<string, any>): string {
  const message = String(payload.error?.message || payload.message || '').trim()
  const lowered = message.toLowerCase()
  if (
    status === 404 ||
    lowered.includes('not found') ||
    lowered.includes('expired') ||
    message.includes('过期') ||
    message.includes('不存在')
  ) {
    return t('videoStudio.videoExpiredError')
  }
  return message || t('videoStudio.loadVideoError')
}

async function readVideoBlob(item: VideoHistoryItem, onProgress?: (progress: number) => void): Promise<Blob> {
  onProgress?.(4)
  const cached = await readCachedVideoBlob(item.taskId)
  if (cached && cached.size > 0) {
    onProgress?.(100)
    return cached.type.startsWith('video/') ? cached : new Blob([cached], { type: 'video/mp4' })
  }

  const key = selectedKey.value?.key
  if (!key) throw new Error(t('videoStudio.noKeys'))

  onProgress?.(8)
  const response = await fetch(item.sourceUrl, {
    headers: { Authorization: `Bearer ${key}` }
  })
  if (!response.ok) {
    const payload = await readJSON(response)
    throw new Error(describeVideoFetchError(response.status, payload))
  }
  const mediaType = (response.headers.get('Content-Type') || '').split(';', 1)[0].trim().toLowerCase()
  const totalBytes = Number(response.headers.get('Content-Length') || 0)
  let blob: Blob
  if (!response.body) {
    blob = await response.blob()
    onProgress?.(100)
  } else {
    const reader = response.body.getReader()
    const chunks: Uint8Array[] = []
    let receivedBytes = 0
    let chunkCount = 0
    while (true) {
      const { done, value } = await reader.read()
      if (done) break
      if (!value) continue
      chunks.push(value)
      receivedBytes += value.byteLength
      chunkCount += 1
      const progress = totalBytes > 0
        ? Math.min(99, Math.round((receivedBytes / totalBytes) * 100))
        : Math.min(95, 6 + chunkCount * 4)
      onProgress?.(progress)
    }
    blob = new Blob(chunks, { type: mediaType || 'video/mp4' })
    onProgress?.(100)
  }
  if (!blob.size) throw new Error(t('videoStudio.loadVideoError'))
  // Some upstreams send MP4 data as application/octet-stream. Downloads work either way,
  // but the browser video element needs a playable media MIME type for Blob URLs.
  const playable = mediaType.startsWith('video/') ? blob : new Blob([blob], { type: 'video/mp4' })
  await writeCachedVideoBlob(item.taskId, playable)
  await pruneCachedVideos(videoHistory.value.map((entry) => entry.taskId))
  return playable
}

async function loadVideoPreview(item: VideoHistoryItem) {
  if (isVideoPreviewLoading(item.taskId)) return

  addLoadingTask(videoPreviewLoadingIds, item.taskId)
  updateTaskProgress(videoPreviewProgress, item.taskId, 2)
  videoPreviewErrors.value = { ...videoPreviewErrors.value, [item.taskId]: '' }
  try {
    const blob = await readVideoBlob(item, (progress) => updateTaskProgress(videoPreviewProgress, item.taskId, progress))
    const previousURL = videoPreviewUrls.value[item.taskId]
    if (previousURL) URL.revokeObjectURL(previousURL)
    videoPreviewUrls.value = { ...videoPreviewUrls.value, [item.taskId]: URL.createObjectURL(blob) }
  } catch (error) {
    console.error('Failed to load generated video preview:', error)
    videoPreviewErrors.value = {
      ...videoPreviewErrors.value,
      [item.taskId]: error instanceof Error && error.message ? error.message : t('videoStudio.loadVideoError')
    }
  } finally {
    removeLoadingTask(videoPreviewLoadingIds, item.taskId)
  }
}

async function loadVideoPreviews() {
  if (!selectedKey.value?.key) return
  await Promise.all(videoHistory.value.map((item) => loadVideoPreview(item)))
}

async function downloadVideo(item: VideoHistoryItem) {
  if (isVideoDownloadLoading(item.taskId)) return

  addLoadingTask(videoDownloadLoadingIds, item.taskId)
  updateTaskProgress(videoDownloadProgress, item.taskId, 2)
  errorMessage.value = ''
  try {
    const blob = await readVideoBlob(item, (progress) => updateTaskProgress(videoDownloadProgress, item.taskId, progress))
    const downloadURL = URL.createObjectURL(blob)
    const anchor = document.createElement('a')
    anchor.href = downloadURL
    anchor.download = `generated-video-${item.taskId}.mp4`
    anchor.style.display = 'none'
    document.body.appendChild(anchor)
    anchor.click()
    anchor.remove()
    window.setTimeout(() => URL.revokeObjectURL(downloadURL), 1000)
  } catch (error) {
    console.error('Failed to download generated video:', error)
    errorMessage.value = error instanceof Error && error.message ? error.message : t('videoStudio.downloadVideoError')
  } finally {
    removeLoadingTask(videoDownloadLoadingIds, item.taskId)
  }
}

function wait(milliseconds: number): Promise<void> {
  return new Promise((resolve) => window.setTimeout(resolve, milliseconds))
}

async function pollVideoTask(requestID: string, key: string): Promise<boolean> {
  const token = ++pollGenerationToken
  for (let attempt = 0; attempt < 90; attempt += 1) {
    await wait(2000)
    if (token !== pollGenerationToken) return false
    const statusResponse = await fetch(buildGatewayUrl(`/v1/videos/${encodeURIComponent(requestID)}`), { headers: { Authorization: `Bearer ${key}` } })
    const statusPayload = await readJSON(statusResponse)
    if (!statusResponse.ok) throw new Error(statusPayload.error?.message || `HTTP ${statusResponse.status}`)
    const upstreamStatus = String(statusPayload.status || statusPayload.state || '').toLowerCase()
    generationProgress.value = responseProgress(statusPayload, Math.min(95, 20 + Math.round(((attempt + 1) / 90) * 75)))
    if (upstreamStatus === 'done' || upstreamStatus === 'completed' || upstreamStatus === 'succeeded') {
      videoUrl.value = videoResultURL(statusPayload, requestID)
      rememberVideoResult(requestID, videoUrl.value)
      const latestVideo = videoHistory.value[0]
      if (latestVideo) await loadVideoPreview(latestVideo)
      generationProgress.value = 100
      clearPendingTask()
      return true
    }
    if (upstreamStatus === 'failed' || upstreamStatus === 'error' || upstreamStatus === 'cancelled') {
      clearPendingTask()
      throw new Error(statusPayload.error?.message || statusPayload.message || t('videoStudio.generateError'))
    }
    status.value = 'rendering'
  }
  return false
}

async function resumePendingTask() {
  const pending = pendingTask.value
  const key = selectedKey.value?.key
  if (!pending || !key || generating.value) return
  generating.value = true
  taskId.value = pending.requestID
  prompt.value = pending.prompt
  model.value = pending.model
  duration.value = pending.duration
  resolution.value = pending.resolution
  aspectRatio.value = pending.aspectRatio
  status.value = 'queued'
  generationProgress.value = 18
  errorMessage.value = ''
  try {
    const completed = await pollVideoTask(pending.requestID, key)
    if (!completed) errorMessage.value = t('videoStudio.timeout')
  } catch (error) {
    errorMessage.value = error instanceof Error ? error.message : t('videoStudio.generateError')
  } finally {
    generating.value = false
    status.value = 'idle'
  }
}

async function generate() {
  const key = selectedKey.value?.key
  if (!key || !canGenerate.value) return

  generating.value = true
  pollGenerationToken += 1
  generationProgress.value = 5
  status.value = 'submitting'
  errorMessage.value = ''
  taskId.value = ''
  videoUrl.value = ''

  try {
    const body: Record<string, unknown> = {
      model: model.value,
      prompt: prompt.value.trim(),
      duration: duration.value,
      resolution: resolution.value,
      aspect_ratio: aspectRatio.value
    }
    if (referenceImage.value) body.image = await fileToDataURL(referenceImage.value)
    generationProgress.value = 10

    const createResponse = await fetch(buildGatewayUrl('/v1/videos/generations'), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${key}` },
      body: JSON.stringify(body)
    })
    const createPayload = await readJSON(createResponse)
    if (!createResponse.ok) throw new Error(createPayload.error?.message || `HTTP ${createResponse.status}`)

    const requestID = String(createPayload.request_id || createPayload.id || '').trim()
    if (!requestID) throw new Error(t('videoStudio.emptyResponse'))
    taskId.value = requestID
    savePendingTask({ requestID, prompt: prompt.value.trim(), model: model.value, duration: duration.value, resolution: resolution.value, aspectRatio: aspectRatio.value, createdAt: Date.now() })
    status.value = 'queued'
    generationProgress.value = responseProgress(createPayload, 18)

    const completed = await pollVideoTask(requestID, key)
    if (!completed) throw new Error(t('videoStudio.timeout'))
  } catch (error) {
    errorMessage.value = error instanceof Error ? error.message : t('videoStudio.generateError')
    status.value = 'idle'
  } finally {
    generating.value = false
  }
}

function clearResult() {
  pollGenerationToken += 1
  clearPendingTask()
  taskId.value = ''
  videoUrl.value = ''
  errorMessage.value = ''
  status.value = 'idle'
  videoHistory.value = []
  saveVideoHistory()
  releaseVideoPreviewURLs()
  void pruneCachedVideos([])
}

onMounted(() => {
  loadVideoHistory()
  loadPendingTask()
  void loadKeys().then(() => resumePendingTask())
})
watch(selectedKeyId, () => {
  releaseVideoPreviewURLs()
  void loadVideoPreviews()
})
onBeforeUnmount(() => {
  pollGenerationToken += 1
  releaseReferenceImagePreview()
  releaseVideoPreviewURLs()
})
</script>
