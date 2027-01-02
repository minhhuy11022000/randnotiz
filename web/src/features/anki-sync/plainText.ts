/** Longer fields are cut, like in the app. A word or its meaning never needs more. */
export const MAX_FIELD_LENGTH = 300

const ENTITIES: Record<string, string> = {
  nbsp: ' ', lt: '<', gt: '>', quot: '"', apos: "'", amp: '&',
  auml: 'ä', ouml: 'ö', uuml: 'ü', Auml: 'Ä', Ouml: 'Ö', Uuml: 'Ü', szlig: 'ß',
}

/** Turns an Anki field into plain text. Must give the same result as AnkiText.swift in the app. */
export function plainText(field: string): string {
  let text = field
    .replace(/<(style|script)\b.*?<\/\1>/gis, '')
    .replace(/<(br|\/div|\/p|\/li|\/tr)\b[^>]*>/gi, ' ')
    .replace(/<[^>]*>/g, '')
    .replace(/\[(sound|anki):[^\]]*\]/gi, '')
  // From the inside out, because clozes can be nested.
  for (let before = ''; before !== text; ) {
    before = text
    text = text.replace(/\{\{c\d+::((?:(?!\{\{|\}\}|::).)*)(?:::(?:(?!\{\{|\}\}).)*)?\}\}/gis, '$1')
  }
  text = text.replace(/&(#x[0-9a-f]+|#\d+|\w+);/gi, (whole, name: string) => decode(name) ?? whole)
  return [...text.split(/\s+/).filter(Boolean).join(' ')].slice(0, MAX_FIELD_LENGTH).join('')
}

function decode(name: string): string | undefined {
  if (!name.startsWith('#')) return ENTITIES[name]
  const code = /^#x/i.test(name) ? parseInt(name.slice(2), 16) : parseInt(name.slice(1), 10)
  const isScalar = code <= 0x10ffff && !(code >= 0xd800 && code <= 0xdfff)
  // Postgres can't store a null character.
  return isScalar && code > 0 ? String.fromCodePoint(code) : undefined
}
