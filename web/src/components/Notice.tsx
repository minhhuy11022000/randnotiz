import type { ReactNode } from 'react'
import styles from './Notice.module.css'
import { classes } from './classes'

interface Props {
  /** `alert` for a problem, so screen readers read it at once. */
  role: 'status' | 'alert'
  className?: string
  children: ReactNode
}

export function Notice({ role, className, children }: Props) {
  return (
    <p className={classes(styles.notice, className)} role={role}>
      {children}
    </p>
  )
}
