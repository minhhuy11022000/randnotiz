import { expect, it } from 'vitest'
import { plainText } from './plainText'

// The same cases as `fieldsBecomePlainText` in SentenceTests.swift.
it.each([
  ['<b>der&nbsp;Hund</b><br>', 'der Hund'],
  ['dog &amp; hound [sound:hund.mp3]', 'dog & hound'],
  ['sich ärgern {{c1::über}}', 'sich ärgern über'],
  ['kämpfen {{c1::für::Ziel}}', 'kämpfen für'],
  ['{{c1::a {{c2::b::x}} c}}', 'a b c'],
  ['<div>eins</div><div>zwei</div>', 'eins zwei'],
  ['<style>.a{color:red}</style>Haus', 'Haus'],
  ['gr&uuml;n &#228; &#xDF; &bogus; A & B', 'grün ä ß &bogus; A & B'],
  ['etw/jdn [Akk]', 'etw/jdn [Akk]'],
  ['{{c1::offen', '{{c1::offen'],
  ['a&#0;b', 'a&#0;b'],
  ['😀'.repeat(301), '😀'.repeat(300)],
])('turns %s into plain text', (field, expected) => {
  expect(plainText(field)).toBe(expected)
})
