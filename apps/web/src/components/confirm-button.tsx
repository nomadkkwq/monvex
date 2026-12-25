"use client";

import { useId, useRef, type ReactNode } from "react";

/** Asks before something that cannot be undone. The native dialog keeps focus inside, and Escape cancels. */
export function ConfirmButton({
  label,
  title,
  children,
  confirmLabel,
  disabled,
  onConfirm,
}: {
  label: string;
  title: string;
  children: ReactNode;
  confirmLabel: string;
  disabled?: boolean;
  onConfirm: () => void;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  return (
    <>
      <button type="button" className="btn btn-danger btn-sm" disabled={disabled} onClick={() => dialog.current?.showModal()}>
        {label}
      </button>
      <dialog
        ref={dialog}
        className="dialog"
        aria-labelledby={titleId}
        onClick={(e) => {
          if (e.target === dialog.current) dialog.current?.close(); // the backdrop
        }}
      >
        <div className="dialog-body">
          <h2 id={titleId}>{title}</h2>
          <div className="muted">{children}</div>
          <div className="dialog-actions">
            <button type="button" className="btn btn-secondary btn-sm" onClick={() => dialog.current?.close()}>
              Keep it
            </button>
            <button
              type="button"
              className="btn btn-danger btn-sm"
              onClick={() => {
                dialog.current?.close();
                onConfirm();
              }}
            >
              {confirmLabel}
            </button>
          </div>
        </div>
      </dialog>
    </>
  );
}
