import React, {useCallback, useEffect, useRef, useState} from 'react';
import clsx from 'clsx';
import styles from './styles.module.css';

// The theme sizes the sidebar, its contents and the main column from this
// variable (300px by default). Setting it on <html> overrides the theme's :root
// value everywhere at once.
export const WIDTH_VARIABLE = '--doc-sidebar-width';
export const STORAGE_KEY = 'jeap.docSidebarWidth';
export const DEFAULT_WIDTH = 300;
export const MIN_WIDTH = 200;
export const MAX_WIDTH = 600;
export const KEYBOARD_STEP = 20;
// Set on <html> while dragging: switches off the sidebar's width transition
// (it would lag behind the pointer) and text selection.
const RESIZING_CLASS = 'doc-sidebar-resizing';

// The sidebar never takes more than half the window, so the page stays readable.
function maxWidth() {
  return Math.max(MIN_WIDTH, Math.min(MAX_WIDTH, Math.floor(window.innerWidth / 2)));
}

export function clampWidth(width) {
  return Math.round(Math.min(maxWidth(), Math.max(MIN_WIDTH, width)));
}

function applyWidth(width) {
  document.documentElement.style.setProperty(WIDTH_VARIABLE, `${width}px`);
}

// localStorage can be unavailable (privacy mode, blocked storage); the width
// then simply lasts for the current page only.
function readStoredWidth() {
  try {
    const stored = Number.parseInt(window.localStorage.getItem(STORAGE_KEY), 10);
    return Number.isFinite(stored) ? clampWidth(stored) : null;
  } catch {
    return null;
  }
}

function storeWidth(width) {
  try {
    if (width === null) {
      window.localStorage.removeItem(STORAGE_KEY);
    } else {
      window.localStorage.setItem(STORAGE_KEY, String(width));
    }
  } catch {
    // see readStoredWidth
  }
}

export default function SidebarResizeHandle() {
  const [width, setWidth] = useState(DEFAULT_WIDTH);
  const [dragging, setDragging] = useState(false);
  const drag = useRef(null);

  // Restore the width the reader chose last time.
  useEffect(() => {
    const stored = readStoredWidth();
    if (stored !== null) {
      applyWidth(stored);
      setWidth(stored);
    }
  }, []);

  const resizeTo = useCallback((next, persist) => {
    const clamped = clampWidth(next);
    applyWidth(clamped);
    setWidth(clamped);
    if (persist) {
      storeWidth(clamped);
    }
  }, []);

  const reset = useCallback(() => {
    document.documentElement.style.removeProperty(WIDTH_VARIABLE);
    setWidth(DEFAULT_WIDTH);
    storeWidth(null);
  }, []);

  const endDrag = useCallback(() => {
    if (!drag.current) {
      return;
    }
    storeWidth(drag.current.width);
    drag.current = null;
    setDragging(false);
    document.documentElement.classList.remove(RESIZING_CLASS);
  }, []);

  // Never leave <html> in the resizing state if the page navigates mid-drag.
  useEffect(() => () => document.documentElement.classList.remove(RESIZING_CLASS), []);

  const onPointerDown = (event) => {
    if (event.button !== 0) {
      return;
    }
    event.preventDefault();
    event.currentTarget.setPointerCapture?.(event.pointerId);
    drag.current = {startX: event.clientX, startWidth: width, width};
    setDragging(true);
    document.documentElement.classList.add(RESIZING_CLASS);
  };

  const onPointerMove = (event) => {
    if (!drag.current) {
      return;
    }
    const next = clampWidth(drag.current.startWidth + event.clientX - drag.current.startX);
    drag.current.width = next;
    resizeTo(next, false);
  };

  const onKeyDown = (event) => {
    const step = {ArrowLeft: -KEYBOARD_STEP, ArrowRight: KEYBOARD_STEP}[event.key];
    if (step !== undefined) {
      event.preventDefault();
      resizeTo(width + step, true);
    } else if (event.key === 'Home') {
      event.preventDefault();
      resizeTo(MIN_WIDTH, true);
    } else if (event.key === 'End') {
      event.preventDefault();
      resizeTo(MAX_WIDTH, true);
    } else if (event.key === 'Enter') {
      event.preventDefault();
      reset();
    }
  };

  return (
    // A focusable separator is the ARIA pattern for a resizable splitter.
    <div
      role="separator"
      aria-orientation="vertical"
      aria-label="Resize sidebar"
      aria-valuemin={MIN_WIDTH}
      aria-valuemax={MAX_WIDTH}
      aria-valuenow={width}
      tabIndex={0}
      title="Drag to resize the sidebar, double-click to reset"
      className={clsx(styles.resizeHandle, dragging && styles.resizeHandleActive)}
      onPointerDown={onPointerDown}
      onPointerMove={onPointerMove}
      onPointerUp={endDrag}
      onPointerCancel={endDrag}
      onLostPointerCapture={endDrag}
      onDoubleClick={reset}
      onKeyDown={onKeyDown}
    />
  );
}
