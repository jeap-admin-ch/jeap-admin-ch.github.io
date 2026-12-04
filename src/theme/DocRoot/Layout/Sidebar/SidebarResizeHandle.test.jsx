import {cleanup, fireEvent, render, screen} from '@testing-library/react';
import {afterEach, beforeEach, describe, expect, it} from 'vitest';
import SidebarResizeHandle, {
  DEFAULT_WIDTH,
  KEYBOARD_STEP,
  MAX_WIDTH,
  MIN_WIDTH,
  STORAGE_KEY,
  WIDTH_VARIABLE,
} from './SidebarResizeHandle';

const html = document.documentElement;

function appliedWidth() {
  return html.style.getPropertyValue(WIDTH_VARIABLE);
}

function renderHandle() {
  render(<SidebarResizeHandle />);
  return screen.getByRole('separator', {name: 'Resize sidebar'});
}

function dragBy(handle, dx) {
  fireEvent.pointerDown(handle, {button: 0, clientX: 300, pointerId: 1});
  fireEvent.pointerMove(handle, {clientX: 300 + dx, pointerId: 1});
  fireEvent.pointerUp(handle, {clientX: 300 + dx, pointerId: 1});
}

beforeEach(() => {
  // Wide enough that half the window does not cap MAX_WIDTH.
  window.innerWidth = 1600;
});

afterEach(() => {
  cleanup();
  window.localStorage.clear();
  html.style.removeProperty(WIDTH_VARIABLE);
  html.className = '';
});

describe('SidebarResizeHandle', () => {
  it('starts at the theme default and leaves the width variable alone', () => {
    const handle = renderHandle();
    expect(handle).toHaveAttribute('aria-valuenow', String(DEFAULT_WIDTH));
    expect(handle).toHaveAttribute('aria-orientation', 'vertical');
    expect(appliedWidth()).toBe('');
  });

  it('restores the width stored by an earlier visit', () => {
    window.localStorage.setItem(STORAGE_KEY, '420');
    const handle = renderHandle();
    expect(appliedWidth()).toBe('420px');
    expect(handle).toHaveAttribute('aria-valuenow', '420');
  });

  it('clamps a stored width that is out of range', () => {
    window.localStorage.setItem(STORAGE_KEY, '5000');
    renderHandle();
    expect(appliedWidth()).toBe(`${MAX_WIDTH}px`);
  });

  it('ignores a stored value that is not a number', () => {
    window.localStorage.setItem(STORAGE_KEY, 'wide');
    renderHandle();
    expect(appliedWidth()).toBe('');
  });

  it('resizes by dragging and remembers the width', () => {
    const handle = renderHandle();
    dragBy(handle, 120);
    expect(appliedWidth()).toBe(`${DEFAULT_WIDTH + 120}px`);
    expect(handle).toHaveAttribute('aria-valuenow', String(DEFAULT_WIDTH + 120));
    expect(window.localStorage.getItem(STORAGE_KEY)).toBe(String(DEFAULT_WIDTH + 120));
  });

  it('marks the page as resizing only while dragging', () => {
    const handle = renderHandle();
    fireEvent.pointerDown(handle, {button: 0, clientX: 300, pointerId: 1});
    expect(html).toHaveClass('doc-sidebar-resizing');
    fireEvent.pointerUp(handle, {clientX: 300, pointerId: 1});
    expect(html).not.toHaveClass('doc-sidebar-resizing');
  });

  it('ignores pointer moves without a drag', () => {
    const handle = renderHandle();
    fireEvent.pointerMove(handle, {clientX: 500, pointerId: 1});
    expect(appliedWidth()).toBe('');
  });

  it('keeps the width between the minimum and the maximum', () => {
    const handle = renderHandle();
    dragBy(handle, -1000);
    expect(appliedWidth()).toBe(`${MIN_WIDTH}px`);
    dragBy(handle, 5000);
    expect(appliedWidth()).toBe(`${MAX_WIDTH}px`);
  });

  it('never grows beyond half of a narrow window', () => {
    window.innerWidth = 1000;
    const handle = renderHandle();
    dragBy(handle, 5000);
    expect(appliedWidth()).toBe('500px');
  });

  it('resizes with the arrow keys', () => {
    const handle = renderHandle();
    fireEvent.keyDown(handle, {key: 'ArrowRight'});
    expect(appliedWidth()).toBe(`${DEFAULT_WIDTH + KEYBOARD_STEP}px`);
    fireEvent.keyDown(handle, {key: 'ArrowLeft'});
    fireEvent.keyDown(handle, {key: 'ArrowLeft'});
    expect(appliedWidth()).toBe(`${DEFAULT_WIDTH - KEYBOARD_STEP}px`);
    expect(window.localStorage.getItem(STORAGE_KEY)).toBe(String(DEFAULT_WIDTH - KEYBOARD_STEP));
  });

  it('jumps to the limits with Home and End', () => {
    const handle = renderHandle();
    fireEvent.keyDown(handle, {key: 'End'});
    expect(appliedWidth()).toBe(`${MAX_WIDTH}px`);
    fireEvent.keyDown(handle, {key: 'Home'});
    expect(appliedWidth()).toBe(`${MIN_WIDTH}px`);
  });

  it('resets to the theme default on double-click', () => {
    window.localStorage.setItem(STORAGE_KEY, '450');
    const handle = renderHandle();
    fireEvent.doubleClick(handle);
    expect(appliedWidth()).toBe('');
    expect(handle).toHaveAttribute('aria-valuenow', String(DEFAULT_WIDTH));
    expect(window.localStorage.getItem(STORAGE_KEY)).toBeNull();
  });

  it('resets to the theme default with Enter', () => {
    const handle = renderHandle();
    fireEvent.keyDown(handle, {key: 'ArrowRight'});
    fireEvent.keyDown(handle, {key: 'Enter'});
    expect(appliedWidth()).toBe('');
    expect(window.localStorage.getItem(STORAGE_KEY)).toBeNull();
  });
});
