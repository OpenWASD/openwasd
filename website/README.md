# OpenWASD Website (React + TypeScript + Vite)

Marketing and interactive showcase site for **OpenWASD**, configured for static deployment on **Cloudflare Pages**.

## Local Development

```bash
cd website
npm install
npm run dev
```

## Production Build & Checks

```bash
npm run lint
npm run build
npm run preview
```

## Deploy to Cloudflare Pages

1. Connect the `pauliedunne/openwasd` GitHub repository in **Cloudflare Dashboard → Workers & Pages → Create → Pages → Connect to Git**.
2. Use these build settings:
   - **Framework preset:** `Vite`
   - **Root directory (advanced):** `website`
   - **Build command:** `npm run build`
   - **Build output directory:** `dist`
   - **Environment variable (optional):** `NODE_VERSION` = `22`

`public/_headers` (security headers + 1-year immutable caching for Vite's hashed `/assets/*`) and `public/_redirects` (SPA fallback) are bundled automatically into `dist/`.
