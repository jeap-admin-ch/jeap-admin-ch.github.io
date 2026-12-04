// @ts-check

/** @type {import('@docusaurus/types').Config} */
const config = {
  title: 'jEAP',
  tagline: 'Ship business value, not infrastructure code.',
  favicon: 'img/favicon.ico',

  url: 'https://jeap-admin-ch.github.io',
  baseUrl: '/',

  organizationName: 'jeap-admin-ch',
  projectName: 'jeap-admin-ch.github.io',

  onBrokenLinks: 'throw',
  onBrokenAnchors: 'throw',

  markdown: {
    // jEAP documentation is written in Markdown only, so every page is parsed as CommonMark, the way
    // GitHub renders it. MDX (the Docusaurus default for every file) would reject a stray `<` or `{`
    // in any of the many aggregated repositories and thereby break the whole site, and an .mdx page
    // could run arbitrary JavaScript in the build and in the reader's browser. clone-docs.sh rejects
    // .mdx pages outright, so none reaches the site to be published as broken text.
    format: 'md',
    mermaid: true,
    hooks: {
      onBrokenMarkdownLinks: 'warn',
    },
  },

  i18n: {
    defaultLocale: 'en',
    locales: ['en'],
  },

  themes: [
    '@docusaurus/theme-mermaid',
    // Offline / client-side search. Builds a search index at build time and
    // serves it statically — no external service, no API keys, works on
    // GitHub Pages. https://github.com/easyops-cn/docusaurus-search-local
    [
      '@easyops-cn/docusaurus-search-local',
      /** @type {import('@easyops-cn/docusaurus-search-local').PluginOptions} */
      ({
        hashed: true,
        language: ['en'],
        indexDocs: true,
        indexBlog: false,
        indexPages: false,
        docsRouteBasePath: '/docs',
        highlightSearchTermsOnTargetPage: true,
        searchBarShortcut: true,
        searchBarPosition: 'auto',
      }),
    ],
  ],

  plugins: [
    // Generates llms.txt and llms-full.txt from the docs/ tree (llmstxt.org
    // standard) so AI agents can consume the documentation.
    // See https://docusaurus.io/community/resources#ai-agents
    [
      'docusaurus-plugin-llms',
      {
        generateLLMsTxt: true,
        generateLLMsFullTxt: true,
        generateMarkdownFiles: true,
        docsDir: 'docs',
        title: 'jEAP — Java Enterprise Application Platform',
        description:
          'Documentation for jEAP, the Java Enterprise Application Platform: reusable microservices, libraries, Spring Boot starters and tooling.',
      },
    ],
    ['@matfsw/docusaurus-plantuml-plugin', {theme: 'auto', lazy: true}],
  ],

  presets: [
    [
      'classic',
      /** @type {import('@docusaurus/preset-classic').Options} */
      ({
        docs: {
          // Categories without a _category_.json (sub-folders of a repo's docs/)
          // start collapsed like the ones prepare-docs.sh writes, so the
          // sidebar opens as a short list of chapters. This is the Docusaurus
          // default, spelled out because the sidebar design relies on it.
          sidebarCollapsed: true,
          sidebarItemsGenerator: async function ({defaultSidebarItemsGenerator, ...args}) {
            return defaultSidebarItemsGenerator(args);
          },
        },
        blog: {
          path: 'blog',
          blogTitle: 'jEAP Blog',
          blogDescription: 'News, announcements and insights about the Java Enterprise Application Platform.',
          postsPerPage: 10,
          blogSidebarTitle: 'All posts',
          blogSidebarCount: 'ALL',
          showReadingTime: true,
          feedOptions: {
            type: ['rss', 'atom'],
            xslt: true,
          },
          onInlineTags: 'warn',
          onInlineAuthors: 'warn',
          onUntruncatedBlogPosts: 'warn',
        },
        theme: {
          customCss: './src/css/custom.css',
        },
      }),
    ],
  ],

  themeConfig:
    /** @type {import('@docusaurus/preset-classic').ThemeConfig} */
    ({
      docs: {
        sidebar: {
          // Opening a category closes its open siblings, so at most one
          // chapter per level is expanded and the sidebar stays short.
          autoCollapseCategories: true,
        },
      },
      navbar: {
        title: 'jEAP',
        logo: {
          alt: 'jEAP Logo',
          src: 'img/logo.png',
        },
        items: [
          {
            type: 'docSidebar',
            sidebarId: 'defaultSidebar',
            position: 'left',
            label: 'Documentation',
          },
          {
            to: '/blog',
            label: 'Blog',
            position: 'left',
          },
          {
            href: 'https://github.com/jeap-admin-ch',
            label: 'GitHub',
            position: 'right',
          },
        ],
      },
      footer: {
        style: 'dark',
        links: [
          {
            title: 'Documentation',
            items: [
              {
                label: 'What is jEAP?',
                to: '/docs/what-is-jeap',
              },
              {
                label: 'Using jEAP',
                to: '/docs/using-jeap',
              }
            ],
          },
          {
            title: 'Building Blocks',
            items: [
              {
                label: 'Libraries',
                to: '/docs/building-blocks/libraries',
              },
              {
                label: 'Reusable Microservices',
                to: '/docs/building-blocks/reusable-microservices',
              },
              {
                label: 'Spring Boot Starters',
                to: '/docs/building-blocks/spring-boot-starters',
              },
              {
                label: 'Tooling & Registries',
                to: '/docs/building-blocks/tooling',
              }
            ],
          },
          {
            title: 'Blog',
            items: [
              {
                label: 'All posts',
                to: '/blog',
              },
              {
                label: 'Subscribe (RSS)',
                href: 'pathname:///blog/rss.xml',
              },
              {
                label: 'Subscribe (Atom)',
                href: 'pathname:///blog/atom.xml',
              },
            ],
          },
          {
            title: 'More',
            items: [
              {
                label: 'GitHub',
                href: 'https://github.com/jeap-admin-ch',
              },
            ],
          },
        ],
        copyright: `Copyright © ${new Date().getFullYear()} jEAP. Apache 2 Licensed.`,
      },
    }),
};

export default config;
