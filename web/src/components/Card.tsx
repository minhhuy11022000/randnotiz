import type { ComponentPropsWithoutRef, ElementType } from 'react'
import styles from './Card.module.css'
import { classes } from './classes'

type Props<Element extends ElementType> = { as?: Element } & ComponentPropsWithoutRef<Element>

/** A block on the surface colour. `as` keeps the right element, like a form or a fieldset. */
export function Card<Element extends ElementType = 'section'>({ as, className, ...props }: Props<Element>) {
  const Tag: ElementType = as ?? 'section'
  return <Tag className={classes(styles.card, className)} {...props} />
}
