export type ImagePreset = {
  id: string
  label: string
  hint: string
  mode: 'text' | 'edit'
  prompt: string
}

export const imagePresets: ImagePreset[] = [
  {
    id: 'product-background',
    label: '商品换背景',
    hint: '适合闲鱼、电商主图',
    mode: 'edit',
    prompt: '保留商品主体、形状、颜色和文字清晰度，把背景换成简洁的商业场景，柔和自然光，主体居中，适合商品展示。',
  },
  {
    id: 'avatar',
    label: '头像照片',
    hint: '自然、干净、适合社交头像',
    mode: 'edit',
    prompt: '保留人物的主要特征和自然表情，整理光线与背景，生成干净、自然、适合头像使用的照片。',
  },
  {
    id: 'poster',
    label: '宣传海报',
    hint: '先生成画面，再自行核对文字',
    mode: 'text',
    prompt: '制作一张简洁醒目的宣传海报，主体突出，留出标题和副标题空间，版式平衡，适合移动端阅读。',
  },
  {
    id: 'ai-repair',
    label: 'AI 改图',
    hint: '不是无损修复或精准抠图承诺',
    mode: 'edit',
    prompt: '在尽量保留主体和构图的前提下，改善光线、色彩和明显瑕疵，让画面更自然。请注意这是 AI 改图，结果可能与原图不同。',
  },
]

export const imageStyles = [
  { id: 'photo', label: '摄影写实', suffix: '摄影写实风格，真实光线，细节自然' },
  { id: 'anime', label: '动漫插画', suffix: '清晰的动漫插画风格，色彩明快' },
  { id: 'watercolor', label: '水彩', suffix: '轻柔水彩质感，纸张纹理自然' },
  { id: 'minimal', label: '简洁商业', suffix: '简洁商业视觉，干净背景，构图克制' },
]

const IMAGE_DRAFT_KEY = 'sub2api-image-studio-draft-v1'
const MAX_DRAFT_BYTES = 32_000

export type ImageDraft = {
  prompt: string
  mode: 'text' | 'edit'
  size: string
  quality: string
  count: number
  styleId: string
}

export function readImageDraft(): Partial<ImageDraft> {
  try {
    const raw = localStorage.getItem(IMAGE_DRAFT_KEY)
    if (!raw || raw.length > MAX_DRAFT_BYTES) return {}
    const parsed = JSON.parse(raw) as Partial<ImageDraft>
    return parsed && typeof parsed === 'object' ? parsed : {}
  } catch {
    return {}
  }
}

export function writeImageDraft(draft: ImageDraft) {
  try {
    const raw = JSON.stringify(draft)
    if (raw.length <= MAX_DRAFT_BYTES) localStorage.setItem(IMAGE_DRAFT_KEY, raw)
  } catch {
    // Browser storage is optional; generation must continue if it is unavailable.
  }
}
