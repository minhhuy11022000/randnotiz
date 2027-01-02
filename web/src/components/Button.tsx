import type { ButtonHTMLAttributes } from 'react'
import styles from './Button.module.css'
import { classes } from './classes'

interface Props extends ButtonHTMLAttributes<HTMLButtonElement> {
  /** `primary` for the one main action of a page, `link` for everything quiet. */
  variant: 'primary' | 'link'
}

export function Button({ variant, className, ...props }: Props) {
  return <button className={classes(styles[variant], className)} {...props} />
}
