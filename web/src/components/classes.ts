/** Joins class names, leaving out the ones that are off. */
export function classes(...names: (string | undefined | false)[]): string {
  return names.filter(Boolean).join(' ')
}
