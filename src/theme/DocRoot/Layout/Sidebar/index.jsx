import React from 'react';
import SidebarOriginal from '@theme-original/DocRoot/Layout/Sidebar';
import SidebarResizeHandle from './SidebarResizeHandle';

// Adds a drag handle on the right edge of the docs sidebar, so a reader can
// widen it when long chapter names wrap. The handle is left out while the
// sidebar is hidden, where there is nothing to resize.
export default function DocRootLayoutSidebar(props) {
  return (
    <>
      <SidebarOriginal {...props} />
      {!props.hiddenSidebarContainer && <SidebarResizeHandle />}
    </>
  );
}
