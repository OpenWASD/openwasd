# OpenWASD Website (React + TypeScript + Vite)

Marketing and interactive showcase site for **OpenWASD**, configured for static deployment on **Cloudflare Workers (Static Assets)** or **Cloudflare Pages**.

## Local Development

```bash
cd website
npm install
npm run dev
```

## Production Build & Checks

```bash
npm run lint
npm run typecheck
npm run build
npm run preview
```

## Deploy to Cloudflare Workers (Workers Builds)

1. Connect the `pauliedunne/openwasd` GitHub repository in **Cloudflare Dashboard → Workers & Pages → Create → Workers → Connect to Git**.
2. Configure **Build settings**:
   - **Root directory:** `/website`
   - **Build command:** `npm run build`
   - **Deploy command:** `npx wrangler deploy`
   - **Build watch paths → Include paths:** `website/**` *(leave Exclude paths empty)*

`wrangler.jsonc` configures Cloudflare Workers Static Assets (`./dist` with SPA fallback), and `public/_headers` / `public/_redirects` are automatically copied into `dist/`.
