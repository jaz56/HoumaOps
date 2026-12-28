import { defineConfig } from "vite";

export default defineConfig({
  build: {
    assetsInlineLimit: 0, // fonts stay real files: the CSP refuses data: URLs
    rolldownOptions: {
      // No hash in the names: public/sw.js lists these files by hand.
      // nginx sends "no-cache", so the browser still checks for a new version.
      output: { entryFileNames: "[name].js", assetFileNames: "[name][extname]" },
    },
  },
});
