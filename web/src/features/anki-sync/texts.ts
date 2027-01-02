import type { Problem } from './anki'
import type { SyncStep } from './syncDecks'

/** Every text of the sync page. Vietnamese only for now. */
export const texts = {
  intro: 'Chọn deck trong Anki để luyện đặt câu trên iPhone.',
  connectingTitle: 'Đang tìm Anki…',
  connectingHelp: 'Nếu Anki hiện hộp thoại hỏi quyền, chọn Yes.',
  tryAgain: 'Thử lại',
  chooseADeck: 'Chọn ít nhất một deck',
  sync: (count: number) => `Sync ${count} từ`,
  removing: 'Đang xoá…',
  remove: 'Xoá khỏi Supabase',
  lastSync: (iso: string, count: number) =>
    `Lần sync gần nhất: ${new Date(iso).toLocaleString('vi-VN', { dateStyle: 'short', timeStyle: 'short' })}, ${count} từ.`,
  whatIsSent:
    'Chỉ nội dung chữ trong các deck bạn chọn được gửi đi, không có ảnh, âm thanh hay lịch ôn. Mỗi lần sync thay toàn bộ từ của lần trước.',

  synced: (count: number) => `Đã sync ${count} từ. Trên iPhone, mở Randnotiz, vào Luyện tập → Đặt câu là có từ mới.`,
  removed: 'Đã xoá các từ trên Supabase. Từ đã tải về iPhone vẫn còn ở đó.',
  noWords: 'Các deck đã chọn không còn từ nào trong Anki. Chọn lại deck nhé.',
  tooManyWords: 'Nhiều từ quá, không gửi được một lần. Chọn ít deck hơn nhé.',
  uploadFailed: 'Không gửi được lên Supabase. Từ cũ trên đó vẫn còn nguyên. Kiểm tra mạng rồi thử lại.',
  removeFailed: 'Không xoá được. Kiểm tra mạng rồi thử lại.',
  lastSyncFailed: 'Không đọc được lần sync trước từ Supabase. Kiểm tra mạng, và migration 0018 đã chạy chưa.',

  noCardsTitle: 'Anki chưa có thẻ nào',
  noCardsHelp: 'Thêm thẻ vào Anki rồi quay lại trang này.',
  decksLegend: 'Deck trong Anki',
  words: (count: number) => `${count} từ`,
}

export const problems: Record<Problem, { title: string; help: string }> = {
  unreachable: {
    title: 'Chưa thấy Anki',
    help: 'Mở Anki trên máy này và kiểm tra add-on AnkiConnect đã được bật. Trang sẽ tự thử lại khi bạn quay lại đây.',
  },
  denied: {
    title: 'Anki chưa cho phép trang này',
    help: 'Bấm Thử lại, rồi chọn Yes trong hộp thoại hiện ra ở Anki.',
  },
  needsKey: {
    title: 'AnkiConnect đang đòi API key',
    help: 'Trang chưa hỗ trợ API key. Trong Anki, vào Tools → Add-ons → AnkiConnect → Config và đặt "apiKey" về null.',
  },
  failed: {
    title: 'Anki báo lỗi',
    help: 'Kiểm tra Anki có đang mở hộp thoại nào hoặc đang sync không, rồi thử lại.',
  },
}

export function stepText(step: SyncStep): string {
  switch (step.step) {
    case 'reading':
      return 'Đang đọc Anki…'
    case 'notes':
      return `Đang đọc ${step.done}/${step.total} từ…`
    case 'uploading':
      return 'Đang gửi lên…'
  }
}
