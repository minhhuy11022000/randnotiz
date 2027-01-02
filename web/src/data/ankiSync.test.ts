import { expect, it } from 'vitest'
import type { Library } from '../core/sentenceLibrary'
import { isTooLarge, MAX_LIBRARY_BYTES } from './ankiSync'

function library(fieldLength: number): Library {
  return {
    noteTypes: [{ id: 1, name: 'Basic', fields: ['Front'] }],
    notes: [{ id: '1', noteType: 1, deck: 'A', fields: ['x'.repeat(fieldLength)] }],
  }
}

it('refuses words the database would not take', () => {
  expect(isTooLarge(library(1000))).toBe(false)
  expect(isTooLarge(library(MAX_LIBRARY_BYTES))).toBe(true)
})
